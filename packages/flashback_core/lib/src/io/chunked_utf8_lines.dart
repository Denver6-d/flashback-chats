import 'dart:convert';
import 'dart:typed_data';

import 'byte_source.dart';

/// Reads [source] in chunks and calls [onLine] for every line of UTF-8 text.
///
/// Lines are split on the byte `\n` before decoding. That byte never occurs
/// inside a multi-byte UTF-8 sequence, so a character is never broken, however
/// the chunks fall. Each line is then decoded on its own; pure-ASCII lines
/// take a fast path.
///
/// One trailing `\r` is dropped and a leading BOM is dropped. Nothing else is
/// trimmed: trailing spaces and empty lines are data. Malformed UTF-8 becomes
/// U+FFFD instead of failing.
Future<void> forEachLine(
  ByteSource source,
  void Function(String line) onLine, {
  int chunkSize = 256 * 1024,
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  final total = source.length;
  BytesBuilder? carry; // the start of a line that continues in the next chunk
  for (var offset = 0; offset < total; offset += chunkSize) {
    final end = offset + chunkSize < total ? offset + chunkSize : total;
    final chunk = await source.read(offset, end);
    final n = chunk.length;
    var start = 0;
    for (var i = 0; i < n; i++) {
      if (chunk[i] != 0x0A) continue;
      if (carry == null) {
        onLine(_decodeLine(chunk, start, i));
      } else {
        carry.add(Uint8List.sublistView(chunk, start, i));
        final whole = carry.takeBytes();
        carry = null;
        onLine(_decodeLine(whole, 0, whole.length));
      }
      start = i + 1;
    }
    if (start < n) {
      (carry ??= BytesBuilder()).add(Uint8List.sublistView(chunk, start, n));
    }
    onProgress?.call(end, total);
  }
  if (carry != null) {
    final whole = carry.takeBytes();
    onLine(_decodeLine(whole, 0, whole.length));
  }
}

const Utf8Decoder _decoder = Utf8Decoder(allowMalformed: true);

/// Decodes `bytes[start, end)` as one line, without its trailing CR.
String _decodeLine(Uint8List bytes, int start, int end) {
  if (end > start && bytes[end - 1] == 0x0D) end--;
  var ascii = true;
  for (var i = start; i < end; i++) {
    if (bytes[i] >= 0x80) {
      ascii = false;
      break;
    }
  }
  if (ascii) return String.fromCharCodes(bytes, start, end);
  // The decoder drops a leading BOM by itself.
  return _decoder.convert(bytes, start, end);
}
