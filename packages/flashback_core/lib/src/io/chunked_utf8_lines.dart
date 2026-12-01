import 'dart:convert';

import 'byte_source.dart';

/// Reads [source] in chunks, decodes UTF-8 incrementally (a multi-byte
/// character split across two chunks is never broken) and calls [onLine] for
/// every line.
///
/// Lines are split on `\n`; one trailing `\r` is dropped; a leading BOM is
/// dropped. Nothing else is trimmed: trailing spaces and empty lines are data.
Future<void> forEachLine(
  ByteSource source,
  void Function(String line) onLine, {
  int chunkSize = 256 * 1024,
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  final splitter = _LineSplitter(onLine);
  final decoder =
      const Utf8Decoder(allowMalformed: true).startChunkedConversion(splitter);
  final total = source.length;
  for (var offset = 0; offset < total; offset += chunkSize) {
    final end = offset + chunkSize < total ? offset + chunkSize : total;
    decoder.add(await source.read(offset, end));
    onProgress?.call(end, total);
  }
  decoder.close();
}

class _LineSplitter implements Sink<String> {
  _LineSplitter(this._onLine);

  final void Function(String line) _onLine;
  String _carry = '';
  bool _atStart = true;

  @override
  void add(String chunk) {
    if (chunk.isEmpty) return;
    if (_atStart) {
      _atStart = false;
      if (chunk.codeUnitAt(0) == 0xFEFF) chunk = chunk.substring(1);
    }
    var start = 0;
    while (true) {
      final nl = chunk.indexOf('\n', start);
      if (nl < 0) break;
      var line = chunk.substring(start, nl);
      if (_carry.isNotEmpty) {
        line = _carry + line;
        _carry = '';
      }
      _emit(line);
      start = nl + 1;
    }
    if (start < chunk.length) _carry += chunk.substring(start);
  }

  @override
  void close() {
    if (_carry.isNotEmpty) {
      _emit(_carry);
      _carry = '';
    }
  }

  void _emit(String line) {
    final n = line.length;
    if (n > 0 && line.codeUnitAt(n - 1) == 0x0D) {
      line = line.substring(0, n - 1);
    }
    _onLine(line);
  }
}
