import 'dart:convert';

import 'package:flashback_core/flashback_core.dart';
import 'package:web/web.dart' as web;

import 'blob_byte_source.dart';
import 'protocol.dart';

/// The worker side of the protocol: one analysis session at a time, driven
/// by messages. The same worker serves every chat of a visit; [reset] makes
/// it forget the last one. Kept apart from the worker's entry point so it can
/// be tested in a browser without starting a real worker.
class WorkerHost {
  WorkerHost(this._send, {this.now, this.localTime});

  /// Posts a JSON string to the page.
  final void Function(String json) _send;

  /// Fixed "today" for tests; the real clock otherwise.
  final DateTime? now;

  /// Fixed time zone for tests; the device's otherwise.
  final LocalTime? localTime;

  final AnalysisSession _session = AnalysisSession();

  /// The last sources opened, for tests: how many bytes were read.
  List<BlobByteSource> lastSources = const [];
  BlobByteSource? get lastSource => lastSources.isEmpty ? null : lastSources.last;

  void _post(Map<String, Object?> message) => _send(jsonEncode(message));

  void sendReady() => _post({'t': WorkerMessage.ready});

  /// Forgets the chat: its text, its message table, the open export and the
  /// files it came from. Nothing is posted back.
  void reset() {
    _session.dispose();
    lastSources = const [];
  }

  void _progress(int done, int total) =>
      _post({'t': WorkerMessage.progress, 'done': done, 'total': total});

  /// Runs one request and posts its answer: [type] with the data, or an error.
  Future<void> _answer(
    String type,
    Future<Map<String, Object?>> Function() run,
  ) async {
    try {
      final data = await run();
      _post({'t': type, 'data': data});
    } on FlashbackException catch (e) {
      _post({
        't': WorkerMessage.error,
        'code': e.code.name,
        'detail': e.detail,
      });
    } catch (e) {
      // Only the kind of failure crosses, never a message: an exception text
      // could quote the file.
      _post({
        't': WorkerMessage.error,
        'code': null,
        'detail': '${e.runtimeType}',
      });
    }
  }

  /// Opens [file] and parses the chat; posts `inspected` or `error`.
  Future<void> inspect(web.Blob file) =>
      _answer(WorkerMessage.inspected, () async {
        final source = BlobByteSource(file);
        lastSources = [source];
        final info = await _session.inspect(
          source,
          now: now,
          onProgress: _progress,
        );
        return info.toJson();
      });

  /// Opens the [parts] of an Instagram export and lists its conversations;
  /// posts `conversations` or `error`. The parts are read in slices.
  Future<void> openInstagram(List<web.Blob> parts) =>
      _answer(WorkerMessage.conversations, () async {
        lastSources = [for (final part in parts) BlobByteSource(part)];
        final list = await _session.openInstagram(
          lastSources,
          onProgress: _progress,
        );
        return {
          'list': [for (final c in list) c.toJson()],
        };
      });

  /// Handles a JSON command from the page.
  Future<void> command(String json) async {
    final Map<String, Object?> message;
    try {
      message = jsonDecode(json) as Map<String, Object?>;
    } catch (_) {
      return _answer('', () => throw StateError('not a command'));
    }
    switch (message['t']) {
      case WorkerMessage.reset:
        reset();
        return;
      case WorkerMessage.analyze:
        return _answer(WorkerMessage.result, () async {
          final result = await _session.analyze(
            period: Period.values.byName(message['period']! as String),
            customWord: message['word'] as String?,
            onProgress: _progress,
          );
          return result.toJson();
        });
      case WorkerMessage.select:
        return _answer(WorkerMessage.inspected, () async {
          final info = await _session.selectConversation(
            (message['id']! as num).toInt(),
            localTime: localTime,
            onProgress: _progress,
          );
          return info.toJson();
        });
      default:
        return _answer('', () => throw StateError('unknown command'));
    }
  }
}
