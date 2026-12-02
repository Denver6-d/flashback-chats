// Golden images of the summary card: every variant in Arabic and English,
// plus long names, zeros and large numbers. All names and numbers are
// invented.
//
// Golden images are made and compared on Linux (the CI runner) only, exactly:
// see support/goldens.dart. The layout checks run on every system.
import 'package:flashback/app.dart';
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/goldens.dart';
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

/// One golden image: its file name, language, result and people.
typedef CardCase = (String, String, AnalysisResult, List<Person>?);

List<CardCase> cardCases() {
  final builders = <String, AnalysisResult Function(String language)>{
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
  return [
    for (final language in ['ar', 'en']) ...[
      for (final e in builders.entries)
        ('card_${e.key}_$language', language, e.value(language), null),
      (
        'card_long_names_$language',
        language,
        sampleResult(word: wordFor(language)),
        language == 'ar'
            ? const [
                Person('عبدالرحمن بن عبدالعزيز', Gender.he),
                Person('فاطمة الزهراء العلي', Gender.she),
              ]
            : const [
                Person('Mohammed Abdulrahman', Gender.he),
                Person('Fatima Al-Zahraa Ali', Gender.she),
              ],
      ),
    ],
    // A Latin name on an Arabic card.
    (
      'card_mixed_names_ar',
      'ar',
      sampleResult(),
      const [Person('Omar', Gender.he), sara],
    ),
  ];
}

void main() {
  for (final (name, language, result, people) in cardCases()) {
    testWidgets('$name lays out without overflow', (tester) async {
      await pumpCard(tester, result, language: language, people: people);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(cardKey)), cardCanvasSize);
    });

    testWidgets('$name matches its golden image', skip: skipGoldens, (
      tester,
    ) async {
      await pumpCard(tester, result, language: language, people: people);
      await expectLater(
        find.byKey(cardKey),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }

  test('golden images are compared on Linux only', () {
    expect(skipGoldens, !goldensEnabled);
  });
}
