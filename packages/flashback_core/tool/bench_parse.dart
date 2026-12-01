// Developer aid: times each stage of the WhatsApp pipeline on a SYNTHETIC
// 100k-message chat. Usage: dart run tool/bench_parse.dart [messages]
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';

import '../test/generators/synthetic_chat.dart';

Future<void> main(List<String> args) async {
  final n = args.isEmpty ? 100000 : int.parse(args[0]);
  final now = DateTime(2026, 12, 2);
  for (final format in SyntheticFormat.values) {
    final chat = generateChat(messages: n, format: format, seed: 11);
    final bytes = Uint8List.fromList(utf8.encode(chat.text));
    final source = MemoryByteSource(bytes);

    for (var round = 0; round < 2; round++) {
      final sw = Stopwatch()..start();
      var lines = 0;
      await forEachLine(source, (_) => lines++);
      final tLines = sw.elapsedMilliseconds;

      sw.reset();
      final h = WaHeader();
      var headers = 0;
      await forEachLine(source, (l) {
        if (h.match(l)) headers++;
      });
      final tHeader = sw.elapsedMilliseconds;

      sw.reset();
      final f = await sniffWhatsApp(source, now: now);
      final tSniff = sw.elapsedMilliseconds;

      sw.reset();
      var msgs = 0;
      await parseWhatsAppText(source, f, (t, s, k, text) => msgs++);
      final tParse = sw.elapsedMilliseconds;

      sw.reset();
      final c = await parseWhatsAppChat(source, now: now);
      final tChat = sw.elapsedMilliseconds;

      sw.reset();
      analyze(c.table, c.meta, period: Period.wholeChat);
      final tAnalyze = sw.elapsedMilliseconds;

      if (round == 1) {
        stdout.writeln('${format.name}: lines=$lines headers=$headers '
            'msgs=$msgs | read $tLines ms, read+header $tHeader ms, '
            'sniff $tSniff ms, parse-pass $tParse ms, '
            'full parse $tChat ms, analyze $tAnalyze ms');
      }
    }
  }
}
