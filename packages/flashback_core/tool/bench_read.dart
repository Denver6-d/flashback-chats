// Developer aid: where does line reading spend its time? SYNTHETIC data only.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';

import '../test/generators/synthetic_chat.dart';

class _Count implements Sink<String> {
  int chars = 0;
  @override
  void add(String s) => chars += s.length;
  @override
  void close() {}
}

Future<void> main() async {
  final chat = generateChat(
      messages: 100000, format: SyntheticFormat.androidArabic, seed: 11);
  final bytes = Uint8List.fromList(utf8.encode(chat.text));
  final source = MemoryByteSource(bytes);
  for (var round = 0; round < 3; round++) {
    final sw = Stopwatch()..start();
    final whole = utf8.decode(bytes, allowMalformed: true);
    final tWhole = sw.elapsedMilliseconds;

    sw.reset();
    final sink = _Count();
    final dec =
        const Utf8Decoder(allowMalformed: true).startChunkedConversion(sink);
    const chunk = 256 * 1024;
    for (var o = 0; o < bytes.length; o += chunk) {
      final e = o + chunk < bytes.length ? o + chunk : bytes.length;
      dec.add(Uint8List.sublistView(bytes, o, e));
    }
    dec.close();
    final tChunked = sw.elapsedMilliseconds;

    sw.reset();
    var n = 0, start = 0;
    for (var i = 0; i < whole.length; i++) {
      if (whole.codeUnitAt(i) == 0x0A) {
        whole.substring(start, i);
        start = i + 1;
        n++;
      }
    }
    final tSplit = sw.elapsedMilliseconds;

    sw.reset();
    var lines = 0;
    await forEachLine(source, (_) => lines++);
    final tLines = sw.elapsedMilliseconds;

    stdout.writeln('round $round: decode whole $tWhole ms, chunked $tChunked ms '
        '(${sink.chars} chars), split $tSplit ms ($n), forEachLine $tLines ms');
  }
}
