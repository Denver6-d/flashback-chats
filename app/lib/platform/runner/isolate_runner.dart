import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';

import '../picker/source_picker.dart';
import 'analysis_runner.dart';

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

/// A file that is opened by the first read and can be closed in between:
/// the next read opens it again.
class PathByteSource implements ByteSource {
  PathByteSource(this._path) : length = File(_path).lengthSync();

  final String _path;
  RandomAccessFile? _file;

  @override
  final int length;

  @override
  String get name => 'picked file';

  @override
  Future<Uint8List> read(int start, int end) async {
    final file = _file ??= await File(_path).open();
    await file.setPosition(start);
    return file.read(end - start);
  }

  Future<void> close() async {
    final file = _file;
    _file = null;
    await file?.close();
  }
}

/// Runs the analysis session in a background Dart isolate.
///
/// The isolate receives a file path, opens the file itself and keeps the
/// parsed chat. (A bundled sample has no path: its bytes are sent instead.)
/// Only names, counts and dates are sent back. [cancel] kills the isolate,
/// which frees everything it held.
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
        case 'inspected' || 'result' || 'conversations':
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
      // cancel() can come between the request and this moment.
      if (_closed) throw const AnalysisCancelled();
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
    PickedFile file, {
    RunnerProgress? onProgress,
  }) async {
    final data = await _request(['inspect', _target(file)], onProgress);
    return ChatInspection.fromJson(_deepCast(data));
  }

  @override
  Future<List<IgConversation>> openInstagram(
    List<PickedFile> parts, {
    RunnerProgress? onProgress,
  }) async {
    final data = await _request([
      'openInstagram',
      [for (final part in parts) _target(part)],
    ], onProgress);
    return [
      for (final c in _deepCast(data)['list']! as List<Object?>)
        IgConversation.fromJson(c! as Map<String, Object?>),
    ];
  }

  @override
  Future<ChatInspection> selectConversation(
    int id, {
    RunnerProgress? onProgress,
  }) async {
    final data = await _request(['select', id], onProgress);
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

  /// What the isolate opens: the path of a picked file, or the bytes of a
  /// bundled sample.
  static Object _target(PickedFile file) => file.bytes ?? file.path;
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
  // The parts of the open Instagram export. They are opened for one command
  // at a time, so that nothing holds the picker's copies in between.
  var parts = <ByteSource>[];
  Future<void> closeParts() async {
    for (final part in parts) {
      if (part is PathByteSource) await part.close();
    }
  }

  out.send(commands.sendPort);

  void progress(int done, int total) =>
      out.send({'t': 'progress', 'done': done, 'total': total});

  commands.listen((message) async {
    final command = message! as List<Object?>;
    try {
      switch (command[0]) {
        case 'inspect':
          final target = command[1];
          final info = target is Uint8List
              ? await session.inspect(
                  MemoryByteSource(target, name: 'sample'),
                  onProgress: progress,
                )
              : await _inspectFile(session, target! as String, progress);
          out.send({'t': 'inspected', 'data': info.toJson()});
        case 'openInstagram':
          parts = [
            for (final target in command[1]! as List<Object?>)
              target is Uint8List
                  ? MemoryByteSource(target, name: 'sample')
                  : PathByteSource(target! as String),
          ];
          // Closed before the answer: the caller may delete the files as soon
          // as it has it.
          final list = await session
              .openInstagram(parts, onProgress: progress)
              .whenComplete(closeParts);
          out.send({
            't': 'conversations',
            'data': {
              'list': [for (final c in list) c.toJson()],
            },
          });
        case 'select':
          final info = await session
              .selectConversation(command[1]! as int, onProgress: progress)
              .whenComplete(closeParts);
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
