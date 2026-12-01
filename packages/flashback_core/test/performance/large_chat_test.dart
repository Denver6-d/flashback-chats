// Performance check (docs/plan.md, section 9.1): a 100k-message chat must be
// parsed and analyzed within the budget. VM only: too heavy for the Chrome run.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../generators/synthetic_chat.dart';
import '../support/fixtures.dart';

/// Plan budget for 100k messages on a mid-range phone.
const int budgetMs = 2000;

Future<({int parseMs, int analyzeMs, int wordMs, WhatsAppChat chat})> _run(
    Uint8List bytes) async {
  final source = MemoryByteSource(bytes);
  final sw = Stopwatch()..start();
  final chat = await parseWhatsAppChat(source, now: testNow);
  final parseMs = sw.elapsedMilliseconds;
  sw.reset();
  for (final p in Period.values) {
    analyze(chat.table, chat.meta, period: p);
  }
  final analyzeMs = sw.elapsedMilliseconds;
  sw.reset();
  await countWhatsAppWord(chat, source, CustomWordMatcher.tryCreate('حبيبي')!);
  final wordMs = sw.elapsedMilliseconds;
  return (parseMs: parseMs, analyzeMs: analyzeMs, wordMs: wordMs, chat: chat);
}

void main() {
  for (final format in SyntheticFormat.values) {
    test('100k messages, ${format.name}: parse + analyze within $budgetMs ms',
        () async {
      // Warm the JIT first: the app itself is AOT-compiled, so the steady
      // state is what matters. Then time three runs and judge the median.
      final warm = generateChat(messages: 20000, format: format, seed: 3);
      await _run(Uint8List.fromList(utf8.encode(warm.text)));

      final big = generateChat(messages: 100000, format: format, seed: 11);
      final bytes = Uint8List.fromList(utf8.encode(big.text));
      final totals = <int>[];
      for (var run = 1; run <= 3; run++) {
        final r = await _run(bytes);
        totals.add(r.parseMs + r.analyzeMs);
        // ignore: avoid_print
        print('PERF ${format.name} run $run: 100000 messages, '
            '${(bytes.length / 1048576).toStringAsFixed(1)} MB: '
            'parse ${r.parseMs} ms + analyze (4 periods) ${r.analyzeMs} ms = '
            '${r.parseMs + r.analyzeMs} ms; custom-word pass ${r.wordMs} ms');

        expect(r.chat.table.length, big.rows);
        final whole =
            analyze(r.chat.table, r.chat.meta, period: Period.wholeChat);
        expect(whole.totalMessages.perSender, big.countablePerSender);
        expect(whole.laughs.perSender, big.laughsPerSender);
      }
      totals.sort();
      // ignore: avoid_print
      print('PERF ${format.name} median: ${totals[1]} ms (budget $budgetMs ms)');
      expect(totals[1], lessThan(budgetMs));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
