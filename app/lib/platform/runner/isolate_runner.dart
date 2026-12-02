import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';

import 'analysis_runner.dart';

AnalysisRunner createAnalysisRunner() => IsolateRunner();

/// Random access to a file on disk, for the zip reader.
class FileByteSource implements ByteSource {
  FileByteSource(this._file, this.length, this.name);

  final RandomAccessFile _file;

  @override
  final int length;

  @override
  final String name;

  @override
  Future<Uint8List> read(int start, int end) async {
    await _file.setPosition(start);
    return _file.read(end - start);
  }
}

/// Runs the analysis session in a background Dart isolate.
///
/// The isolate receives a file path, opens the file itself and keeps the
/// parsed chat. Only names, counts and dates are sent back. [cancel] kills
/// the isolate, which frees everything it held.
class IsolateRunner implements AnalysisRunner {
  Isolate? _isolate;
  SendPort? _commands;
  ReceivePort? _events;
  Completer<SendPort>? _ready;
  Completer<Map<Object?, Object?>>? _pending;
  RunnerProgress? _onProgress;
  bool _closed = false;

  Future<void> _start() async {
    if (_commands != null) return;
    final events = ReceivePort();
    final ready = Completer<SendPort>();
    // cancel() may fail this while nobody is awaiting it yet.
    ready.future.ignore();
    _events = events;
    _ready = ready;
    events.listen(_onEvent);
    final isolate = await Isolate.spawn(
      _isolateMain,
      events.sendPort,
      debugName: 'flashback-analysis',
      onError: events.sendPort,
      onExit: events.sendPort,
    );
    if (_closed) {
      isolate.kill(priority: Isolate.immediate);
      events.close();
      throw const AnalysisCancelled();
    }
    _isolate = isolate;
    _commands = await ready.future;
  }

  void _onEvent(Object? message) {
    if (message is SendPort) {
      _ready?.complete(message);
      return;
    }
    final pending = _pending;
    if (message is Map<Object?, Object?>) {
      switch (message['t']) {
        case 'progress':
          _onProgress?.call(message['done']! as int, message['total']! as int);
        case 'inspected' || 'result':
          pending?.complete(message['data']! as Map<Object?, Object?>);
        case 'error':
          final code = message['code'] as String?;
          final detail = message['detail'] as String?;
          pending?.completeError(
            code == null
                ? AnalysisFailure(detail ?? 'unknown')
                : FlashbackException(
                    FlashbackErrorCode.values.byName(code),
                    detail,
                  ),
          );
      }
      return;
    }
    // An uncaught error (a two-element list) or the exit notice (null): the
    // isolate is gone.
    if (pending != null && !pending.isCompleted) {
      pending.completeError(
        _closed
            ? const AnalysisCancelled()
            : const AnalysisFailure('the analysis isolate stopped'),
      );
    }
  }

  Future<Map<String, Object?>> _request(
    List<Object?> command,
    RunnerProgress? onProgress,
  ) async {
    if (_closed) throw const AnalysisCancelled();
    if (_pending != null) throw StateError('the runner is busy');
    final completer = Completer<Map<Object?, Object?>>();
    // cancel() may fail this while the isolate is still starting.
    completer.future.ignore();
    _pending = completer;
    _onProgress = onProgress;
    try {
      await _start();
      _commands!.send(command);
      final data = await completer.future;
      return data.cast<String, Object?>();
    } finally {
      _pending = null;
      _onProgress = null;
    }
  }

  @override
  Future<ChatInspection> inspect(
    String path, {
    RunnerProgress? onProgress,
  }) async {
    final data = await _request(['inspect', path], onProgress);
    return ChatInspection.fromJson(_deepCast(data));
  }

  @override
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    RunnerProgress? onProgress,
  }) async {
    final data = await _request([
      'analyze',
      period.name,
      customWord,
    ], onProgress);
    return AnalysisResult.fromJson(_deepCast(data));
  }

  @override
  void cancel() {
    if (_closed) return;
    _closed = true;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _commands = null;
    final ready = _ready;
    if (ready != null && !ready.isCompleted) {
      ready.completeError(const AnalysisCancelled());
    }
    final pending = _pending;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const AnalysisCancelled());
    }
    _events?.close();
    _events = null;
  }

  @override
  void dispose() => cancel();
}

/// Maps that crossed an isolate boundary arrive as `Map<Object?, Object?>`;
/// the models expect string keys all the way down.
Map<String, Object?> _deepCast(Map<Object?, Object?> map) => {
  for (final e in map.entries) e.key! as String: _castValue(e.value),
};

Object? _castValue(Object? value) => switch (value) {
  final Map<Object?, Object?> m => _deepCast(m),
  final List<Object?> l => [for (final v in l) _castValue(v)],
  _ => value,
};

// --- isolate side ---------------------------------------------------------------

void _isolateMain(SendPort out) {
  final commands = ReceivePort();
  final session = AnalysisSession();
  out.send(commands.sendPort);

  void progress(int done, int total) =>
      out.send({'t': 'progress', 'done': done, 'total': total});

  commands.listen((message) async {
    final command = message! as List<Object?>;
    try {
      switch (command[0]) {
        case 'inspect':
          final info = await _inspectFile(
            session,
            command[1]! as String,
            progress,
          );
          out.send({'t': 'inspected', 'data': info.toJson()});
        case 'analyze':
          final result = await session.analyze(
            period: Period.values.byName(command[1]! as String),
            customWord: command[2] as String?,
            onProgress: progress,
          );
          out.send({'t': 'result', 'data': result.toJson()});
      }
    } on FlashbackException catch (e) {
      out.send({'t': 'error', 'code': e.code.name, 'detail': e.detail});
    } catch (e) {
      // Only the kind of failure crosses the boundary, never its message:
      // an exception text could quote the file.
      out.send({'t': 'error', 'code': null, 'detail': '${e.runtimeType}'});
    }
  });
}

Future<ChatInspection> _inspectFile(
  AnalysisSession session,
  String path,
  SessionProgress onProgress,
) async {
  final file = await File(path).open();
  var open = true;
  Future<void> close() async {
    if (!open) return;
    open = false;
    await file.close();
  }

  try {
    final source = FileByteSource(file, await file.length(), 'picked file');
    // The file is closed as soon as the chat text is in memory, before the
    // parse: nothing holds it while the long work runs.
    return await session.inspect(
      source,
      onProgress: onProgress,
      onTextInMemory: close,
    );
  } finally {
    await close();
  }
}
