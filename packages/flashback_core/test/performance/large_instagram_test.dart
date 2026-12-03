// Performance check: an 80,000-message Instagram thread over 8 files, read
// from a zip that also holds media, parsed and analysed. VM only here; the
// Chrome numbers come from the real worker in e2e/tests/instagram.spec.js.
@TestOn('vm')
library;

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../generators/synthetic_instagram.dart';
import '../support/ig_zips.dart';

/// A loose limit, so that a slow machine does not fail. The plan sets no
/// budget for Instagram; about half of the time is JSON decoding.
const int budgetMs = 4000;

Future<({int listMs, int parseMs, int analyzeMs, int wordMs, AnalysisResult r, int rows})>
    _run(SyntheticThread thread, MemoryByteSource zip) async {
  final session = AnalysisSession();
  final sw = Stopwatch()..start();
  final list = await session.openInstagram([zip]);
  final listMs = sw.elapsedMilliseconds;
  sw.reset();
  final info =
      await session.selectConversation(list.single.id, localTime: localPlus3);
  final parseMs = sw.elapsedMilliseconds;
  sw.reset();
  final r = await session.analyze(period: Period.wholeChat);
  final analyzeMs = sw.elapsedMilliseconds;
  sw.reset();
  await session.analyze(period: Period.wholeChat, customWord: 'حبيبي');
  return (
    listMs: listMs,
    parseMs: parseMs,
    analyzeMs: analyzeMs,
    wordMs: sw.elapsedMilliseconds,
    r: r,
    rows: info.messages,
  );
}

void main() {
  test('80k messages over 8 files: parse + analyse within $budgetMs ms',
      () async {
    final warm = generateThread(messages: 10000, seed: 2);
    await _run(warm, MemoryByteSource(warm.zip().bytes));

    final big = generateThread(messages: 80000);
    expect(big.files, hasLength(8));
    final zip = MemoryByteSource(big.zip().bytes);
    final totals = <int>[];
    for (var run = 1; run <= 3; run++) {
      final m = await _run(big, zip);
      totals.add(m.parseMs + m.analyzeMs);
      // ignore: avoid_print
      print('PERF instagram run $run: 80000 messages, 8 files, '
          '${(big.bytes / 1048576).toStringAsFixed(1)} MB JSON in a '
          '${(zip.length / 1048576).toStringAsFixed(1)} MB zip: list '
          '${m.listMs} ms, parse ${m.parseMs} ms + analyse ${m.analyzeMs} ms = '
          '${m.parseMs + m.analyzeMs} ms; with a custom word ${m.wordMs} ms');
      expect(m.r.totalMessages.perSender, big.countable);
      expect(m.r.reels.perSender, big.reels);
      expect(m.r.laughs.perSender, big.laughs);
    }
    totals.sort();
    // ignore: avoid_print
    print('PERF instagram median: ${totals[1]} ms (budget $budgetMs ms)');
    expect(totals[1], lessThan(budgetMs));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
