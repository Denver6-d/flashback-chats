import 'dart:convert';

import 'package:flashback_core/flashback_core.dart';
import 'package:web/web.dart' as web;

import 'blob_byte_source.dart';
import 'protocol.dart';

/// The worker side of the protocol: one analysis session, driven by
/// messages. Kept apart from the worker's entry point so it can be tested in
/// a browser without starting a real worker.
class WorkerHost {
  WorkerHost(this._send, {this.now});

  /// Posts a JSON string to the page.
  final void Function(String json) _send;

  /// Fixed "today" for tests; the real clock otherwise.
  final DateTime? now;

  final AnalysisSession _session = AnalysisSession();

  /// The last source opened, for tests: how many bytes were read.
  BlobByteSource? lastSource;

  void _post(Map<String, Object?> message) => _send(jsonEncode(message));

  void sendReady() => _post({'t': WorkerMessage.ready});

  void _progress(int done, int total) =>
      _post({'t': WorkerMessage.progress, 'done': done, 'total': total});

  /// Opens [file] and parses the chat; posts `inspected` or `error`.
  Future<void> inspect(web.Blob file) async {
    try {
      final source = BlobByteSource(file);
      lastSource = source;
      final info = await _session.inspect(
        source,
        now: now,
        onProgress: _progress,
      );
      _post({'t': WorkerMessage.inspected, 'data': info.toJson()});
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

  /// Handles a JSON command from the page.
  Future<void> command(String json) async {
    try {
      final message = jsonDecode(json) as Map<String, Object?>;
      if (message['t'] != WorkerMessage.analyze) {
        throw StateError('unknown command');
      }
      final result = await _session.analyze(
        period: Period.values.byName(message['period']! as String),
        customWord: message['word'] as String?,
        onProgress: _progress,
      );
      _post({'t': WorkerMessage.result, 'data': result.toJson()});
    } on FlashbackException catch (e) {
      _post({
        't': WorkerMessage.error,
        'code': e.code.name,
        'detail': e.detail,
      });
    } catch (e) {
      _post({
        't': WorkerMessage.error,
        'code': null,
        'detail': '${e.runtimeType}',
      });
    }
  }
}
