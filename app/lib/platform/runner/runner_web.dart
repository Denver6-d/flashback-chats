import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flashback_core/flashback_core.dart';
import 'package:flashback_worker/protocol.dart';
import 'package:web/web.dart' as web;

import '../picker/source_picker.dart';
import 'analysis_runner.dart';
import 'worker_keeper.dart';

/// The page's analysis worker (docs/plan.md, 9.2).
///
/// [check] starts one worker as soon as the app runs and waits for its
/// `ready` message. If that does not arrive within [workerReadyTimeout], the
/// browser cannot analyse a chat off the page's thread, and the app shows
/// "open in Safari or Chrome" instead. There is no fallback that parses on
/// the page's thread.
///
/// That worker is then kept for the whole visit and used for every chat
/// ([keeper]), so picking a second file loads nothing.
class WorkerPool {
  WorkerPool({this.scriptUrl = workerScriptUrl});

  final String scriptUrl;
  Future<bool>? _check;

  late final WorkerKeeper<web.Worker> keeper = WorkerKeeper(
    start: () => web.Worker(scriptUrl.toJS),
    stop: (worker) {
      _detach(worker);
      worker.terminate();
    },
    clear: (worker) {
      _detach(worker);
      worker.postMessage(jsonEncode({'t': WorkerMessage.reset}).toJS);
    },
  );

  static void _detach(web.Worker worker) {
    worker.onmessage = null;
    worker.onerror = null;
  }

  Future<bool> check() => _check ??= _probe();

  Future<bool> _probe() async {
    final ready = Completer<bool>();
    final web.Worker worker;
    try {
      worker = web.Worker(scriptUrl.toJS);
    } catch (_) {
      return false;
    }
    worker.onmessage = ((web.MessageEvent event) {
      if (_typeOf(event.data) == WorkerMessage.ready && !ready.isCompleted) {
        ready.complete(true);
      }
    }).toJS;
    worker.onerror = ((web.Event _) {
      if (!ready.isCompleted) ready.complete(false);
    }).toJS;
    final ok = await ready.future.timeout(
      workerReadyTimeout,
      onTimeout: () => false,
    );
    _detach(worker);
    if (ok) {
      keeper.keep(worker);
    } else {
      worker.terminate();
    }
    return ok;
  }
}

String? _typeOf(JSAny? data) {
  if (!data.isA<JSString>()) return null;
  try {
    final decoded = jsonDecode((data! as JSString).toDart);
    return decoded is Map ? decoded['t'] as String? : null;
  } on FormatException {
    return null;
  }
}

/// Runs one analysis session in the page's Web Worker, which runs the same
/// Dart code as the Android isolate. The picked `File` is posted by
/// reference; only names, counts and dates come back.
///
/// The worker is borrowed from [WorkerPool.keeper] at the first step and
/// given back when the chat is left ([dispose] or [cancel]): it then forgets
/// the chat and serves the next one. Only if a step is still running is the
/// worker ended instead, since a step cannot be stopped half-way.
class WebWorkerRunner implements AnalysisRunner {
  WebWorkerRunner(this._pool);

  static const _stopped = AnalysisFailure('the analysis worker stopped');

  final WorkerPool _pool;
  web.Worker? _worker;
  Completer<Map<String, Object?>>? _pending;
  RunnerProgress? _onProgress;
  bool _closed = false;
  bool _broken = false;

  WorkerKeeper<web.Worker> get _keeper => _pool.keeper;

  bool get _busy {
    final pending = _pending;
    return pending != null && !pending.isCompleted;
  }

  web.Worker _start() {
    final existing = _worker;
    if (existing != null) return existing;
    final worker = _keeper.take(this, cancel);
    worker.onmessage = ((web.MessageEvent event) => _onMessage(
      event.data,
    )).toJS;
    worker.onerror = ((web.Event _) => _crashed()).toJS;
    return _worker = worker;
  }

  /// The worker failed: it is ended, and this chat cannot go on.
  void _crashed() {
    _broken = true;
    if (_worker != null) {
      _worker = null;
      _keeper.release(this, reusable: false);
    }
    _fail(_stopped);
  }

  void _onMessage(JSAny? data) {
    if (!data.isA<JSString>()) return;
    final message =
        jsonDecode((data! as JSString).toDart) as Map<String, Object?>;
    final pending = _pending;
    switch (message['t']) {
      case WorkerMessage.progress:
        _onProgress?.call(
          (message['done']! as num).toInt(),
          (message['total']! as num).toInt(),
        );
      case WorkerMessage.inspected ||
          WorkerMessage.result ||
          WorkerMessage.conversations:
        if (pending != null && !pending.isCompleted) {
          pending.complete((message['data']! as Map<String, Object?>));
        }
      case WorkerMessage.error:
        final code = message['code'] as String?;
        final detail = message['detail'] as String?;
        _fail(
          code == null
              ? AnalysisFailure(detail ?? 'unknown')
              : FlashbackException(
                  FlashbackErrorCode.values.byName(code),
                  detail,
                ),
        );
    }
  }

  void _fail(Object error) {
    final pending = _pending;
    if (pending != null && !pending.isCompleted) pending.completeError(error);
  }

  Future<Map<String, Object?>> _request(
    JSAny message,
    RunnerProgress? onProgress,
  ) async {
    if (_closed) throw const AnalysisCancelled();
    if (_broken) throw _stopped;
    if (_pending != null) throw StateError('the runner is busy');
    final completer = Completer<Map<String, Object?>>();
    // cancel() may fail this before anyone awaits it.
    completer.future.ignore();
    _pending = completer;
    _onProgress = onProgress;
    try {
      _start().postMessage(message);
      return await completer.future;
    } finally {
      _pending = null;
      _onProgress = null;
    }
  }

  @override
  Future<ChatInspection> inspect(
    PickedFile file, {
    RunnerProgress? onProgress,
  }) async {
    final message = JSObject()
      ..setProperty('t'.toJS, WorkerMessage.inspect.toJS)
      ..setProperty('file'.toJS, _handleOf(file));
    final data = await _request(message, onProgress);
    return ChatInspection.fromJson(data);
  }

  /// The browser's File, which the web picker stores in the picked file. A
  /// bundled sample becomes a Blob of its bytes, which the worker reads in
  /// the same way.
  static JSAny _handleOf(PickedFile file) {
    final bytes = file.bytes;
    if (bytes != null) return web.Blob([bytes.toJS].toJS);
    // ignore: invalid_runtime_check_with_js_interop_types
    final handle = file.handle as JSAny?;
    if (handle == null || !handle.isA<web.Blob>()) {
      throw const AnalysisFailure('not a browser file');
    }
    return handle;
  }

  @override
  Future<List<IgConversation>> openInstagram(
    List<PickedFile> parts, {
    RunnerProgress? onProgress,
  }) async {
    final message = JSObject()
      ..setProperty('t'.toJS, WorkerMessage.openInstagram.toJS)
      ..setProperty('files'.toJS, [for (final p in parts) _handleOf(p)].toJS);
    final data = await _request(message, onProgress);
    return [
      for (final c in data['list']! as List<Object?>)
        IgConversation.fromJson(c! as Map<String, Object?>),
    ];
  }

  @override
  Future<ChatInspection> selectConversation(
    int id, {
    RunnerProgress? onProgress,
  }) async {
    final message = jsonEncode({'t': WorkerMessage.select, 'id': id});
    final data = await _request(message.toJS, onProgress);
    return ChatInspection.fromJson(data);
  }

  @override
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    RunnerProgress? onProgress,
  }) async {
    final message = jsonEncode({
      't': WorkerMessage.analyze,
      'period': period.name,
      'word': customWord,
    });
    final data = await _request(message.toJS, onProgress);
    return AnalysisResult.fromJson(data);
  }

  @override
  void cancel() {
    if (_closed) return;
    _closed = true;
    if (_worker != null) {
      _worker = null;
      // A running step cannot be stopped half-way: then the worker is ended.
      _keeper.release(this, reusable: !_busy);
    }
    _fail(const AnalysisCancelled());
  }

  @override
  void dispose() => cancel();
}
