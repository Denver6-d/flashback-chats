// Golden images of the summary card: every variant in Arabic and English,
// plus long names, zeros and large numbers.
//
// The images are made on Windows (`flutter test --update-goldens`) and are
// compared pixel-exactly there; other systems compare block by block, see
// support/golden_comparator.dart. All names and numbers are invented.
import 'dart:typed_data';

import 'package:flashback/app.dart';
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/golden_comparator.dart';
import 'support/pump.dart';
import 'support/sample_results.dart';

const cardKey = ValueKey('golden-card');

/// Pumps the bare card at its own 360x640 size, at 2 device pixels per
/// logical pixel.
Future<void> pumpCard(
  WidgetTester tester,
  AnalysisResult result, {
  required String language,
  List<Person>? people,
}) async {
  usePhone(tester, size: cardCanvasSize, dpr: 2);
  final who = people ?? (language == 'ar' ? arabicPeople : englishPeople);
  await tester.pumpWidget(
    FlashbackApp(
      key: UniqueKey(),
      services: FakeServices().services,
      locale: Locale(language),
      home: RepaintBoundary(
        key: cardKey,
        child: SummaryCard(
          data: buildCardData(result, who, Phrases.of(language)),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The custom word of the samples, per language.
String wordFor(String language) =>
    language == 'ar' ? 'صباح الخير' : 'good morning';

void main() {
  final cases = <String, AnalysisResult Function(String language)>{
    'typed': (l) => sampleResult(word: wordFor(l)),
    'untyped': (l) => sampleResult(
      variant: CardVariant.untyped,
      media: const [380, 518],
      word: wordFor(l),
    ),
    'instagram': (l) => sampleResult(
      source: ChatSource.instagram,
      variant: CardVariant.instagram,
      media: const [520, 1180],
      word: wordFor(l),
    ),
    // No fastest-replier strip and no custom word: the tiles grow to fill
    // the card.
    'no_strip': (l) => sampleResult(fastest: false, word: null),
    'zeros': (l) => sampleResult(
      period: Period.lastWeek,
      start: '2026-11-26',
      end: '2026-12-02',
      days: 7,
      messages: const [2, 1],
      media: const [0, 0],
      voice: const [0, 0],
      laughs: const [0, 0],
      starts: const [1, 0],
      word: wordFor(l),
      wordCounts: const [0, 0],
      streakDays: 1,
      streakStart: '2026-12-02',
      streakEnd: '2026-12-02',
      silent: const [SilentRange('2026-11-27', '2026-12-01', 5)],
      fastest: false,
    ),
    'large_numbers': (l) => sampleResult(
      period: Period.wholeChat,
      start: '2021-06-12',
      end: '2026-12-02',
      days: 2000,
      messages: const [612345, 587655],
      media: const [45000, 54321],
      voice: const [8000, 9999],
      laughs: const [123456, 111111],
      starts: const [4000, 3999],
      word: wordFor(l),
      wordCounts: const [50000, 49999],
      streakDays: 1234,
      streakStart: '2022-01-01',
      streakEnd: '2025-05-18',
      silent: const [SilentRange('2021-07-01', '2022-10-23', 480)],
      winner: 0,
      medians: const [10800, 39600],
      within: const [3, 11],
      withinUnits: const ['hour', 'hour'],
    ),
  };

  for (final language in ['ar', 'en']) {
    cases.forEach((name, build) {
      testWidgets('card $name ($language)', (tester) async {
        await pumpCard(tester, build(language), language: language);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byKey(cardKey),
          matchesGoldenFile('goldens/card_${name}_$language.png'),
        );
      });
    });

    testWidgets('card long names ($language)', (tester) async {
      final people = language == 'ar'
          ? const [
              Person('عبدالرحمن بن عبدالعزيز', Gender.he),
              Person('فاطمة الزهراء العلي', Gender.she),
            ]
          : const [
              Person('Mohammed Abdulrahman', Gender.he),
              Person('Fatima Al-Zahraa Ali', Gender.she),
            ];
      await pumpCard(
        tester,
        sampleResult(word: wordFor(language)),
        language: language,
        people: people,
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(cardKey),
        matchesGoldenFile('goldens/card_long_names_$language.png'),
      );
    });
  }

  testWidgets('a Latin name on an Arabic card, and the reverse', (
    tester,
  ) async {
    await pumpCard(
      tester,
      sampleResult(),
      language: 'ar',
      people: const [Person('Omar', Gender.he), sara],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(cardKey),
      matchesGoldenFile('goldens/card_mixed_names_ar.png'),
    );
  });

  group('the structural comparison used off Windows', () {
    Uint8List flat(int w, int h, int r, int g, int b) {
      final bytes = Uint8List(w * h * 4);
      for (var i = 0; i < bytes.length; i += 4) {
        bytes[i] = r;
        bytes[i + 1] = g;
        bytes[i + 2] = b;
        bytes[i + 3] = 255;
      }
      return bytes;
    }

    test('ignores scattered edge pixels', () {
      final a = flat(64, 64, 13, 11, 26);
      final b = Uint8List.fromList(a);
      // One changed pixel in every block, like anti-aliasing noise.
      for (var y = 0; y < 64; y += 8) {
        for (var x = 0; x < 64; x += 8) {
          b[(y * 64 + x) * 4] = 200;
        }
      }
      final diff = compareBlocks(a, b, width: 64, height: 64);
      expect(diff.sameSize, isTrue);
      expect(diff.blocks, 64);
      expect(diff.differing, 0);
    });

    test('catches a missing or recoloured element', () {
      final a = flat(64, 64, 13, 11, 26);
      final b = Uint8List.fromList(a);
      // A 16x16 "tile" in another colour.
      for (var y = 8; y < 24; y++) {
        for (var x = 8; x < 24; x++) {
          final i = (y * 64 + x) * 4;
          b[i] = 200;
          b[i + 1] = 245;
          b[i + 2] = 96;
        }
      }
      final diff = compareBlocks(a, b, width: 64, height: 64);
      expect(diff.differing, 4);
      expect(diff.fraction, greaterThan(goldenMaxDifferingBlocks));
    });

    test('rejects a different size', () {
      final diff = compareBlocks(
        flat(8, 8, 0, 0, 0),
        flat(8, 16, 0, 0, 0),
        width: 8,
        height: 8,
      );
      expect(diff.sameSize, isFalse);
      expect(diff.fraction, 1);
    });
  });
}
