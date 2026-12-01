// Round trip: generate a synthetic chat, parse it, and compare with what the
// generator knows it wrote. Small sizes, so this also runs in Chrome.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';
import 'synthetic_chat.dart';

void main() {
  for (final format in SyntheticFormat.values) {
    for (final withMedia in [true, false]) {
      test('${format.name}, ${withMedia ? 'with' : 'without'} media', () async {
        final chat = generateChat(
            messages: 3000, format: format, seed: 42, withMedia: withMedia);
        final source =
            MemoryByteSource(Uint8List.fromList(utf8.encode(chat.text)));
        final parsed = await parseWhatsAppChat(source, now: testNow);
        final kinds = <MessageKind, int>{};
        for (var i = 0; i < parsed.table.length; i++) {
          final k = parsed.table.kindAt(i);
          kinds[k] = (kinds[k] ?? 0) + 1;
        }

        expect(parsed.table.length, chat.rows);
        expect(kinds, chat.kinds);
        expect(parsed.meta.participants, chat.participants);
        expect(parsed.meta.firstMs, chat.firstMs);
        expect(parsed.meta.lastMs, chat.lastMs);
        expect(parsed.meta.systemLines, 1);
        expect(parsed.meta.demotedHeaders, 0);
        expect(parsed.meta.warnings, isEmpty);
        expect(
            parsed.meta.dateOrder,
            format == SyntheticFormat.androidArabic
                ? DateOrder.dayMonthYear
                : DateOrder.monthDayYear);
        final android = format != SyntheticFormat.iphoneArabic;
        expect(parsed.meta.mediaTyping,
            android && !withMedia ? MediaTyping.none : MediaTyping.full);

        final r = analyze(parsed.table, parsed.meta, period: Period.wholeChat);
        expect(r.totalMessages.perSender, chat.countablePerSender);
        expect(r.laughs.perSender, chat.laughsPerSender);
        expect(r.cardVariant,
            android && !withMedia ? CardVariant.untyped : CardVariant.typed);
        expect(r.fastestReplier.available, isTrue);
      });
    }
  }

  test('the same seed gives the same chat; another seed a different one', () {
    String make(int seed) => generateChat(
            messages: 200, format: SyntheticFormat.androidEnglish, seed: seed)
        .text;
    expect(make(7), make(7));
    expect(make(7), isNot(make(8)));
  });
}
