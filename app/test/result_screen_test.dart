// The result screen: reveal animation, bottom sheets, what is on the card.
import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/features/result/detail_sheet.dart';
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/result/reveal.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump.dart';
import 'support/sample_results.dart';

Future<void> pumpResult(
  WidgetTester tester,
  ResultView view, {
  String language = 'ar',
  Size size = designSize,
}) => pumpInApp(
  tester,
  ResultScreen(view: view),
  language: language,
  size: size,
);

/// Opacity of a tile during the reveal; 1 once it has fully arrived.
double tileOpacity(WidgetTester tester, TileId tile) {
  final opacity = find.ancestor(
    of: find.byKey(ValueKey('tile-${tile.name}')),
    matching: find.byType(Opacity),
  );
  if (opacity.evaluate().isEmpty) return 1;
  return tester.widget<Opacity>(opacity.first).opacity;
}

double splitBar(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(find.byKey(const ValueKey('card-split')))
    .widthFactor!;

int digitsOf(String text) => int.parse(text.replaceAll(RegExp('[^0-9]'), ''));

void main() {
  final ar = Phrases.of('ar');

  group('reveal animation (fake clock)', () {
    testWidgets('first open: tiles arrive one by one, numbers count up from '
        'zero, the bar grows; about 2.5 seconds in all', (tester) async {
      final view = viewOf(sampleResult());
      await pumpResult(tester, view);
      final order = buildCardData(view.result, view.people, ar).revealOrder;
      expect(order, hasLength(9));

      // Start: nothing has arrived, every number is zero.
      for (final tile in order) {
        expect(tileOpacity(tester, tile), 0, reason: tile.name);
      }
      expect(textOf(tester, 'card-total'), '0');
      expect(textOf(tester, 'card-media'), '0');
      expect(textOf(tester, 'value-streak'), '0 يومًا');
      expect(splitBar(tester), 0);
      expect(view.reveal.played, isTrue, reason: 'this was the first open');

      // Tile k starts about 220 ms after tile k - 1.
      var elapsed = 0;
      Future<void> advanceTo(int ms) async {
        await tester.pump(Duration(milliseconds: ms - elapsed));
        elapsed = ms;
      }

      for (var k = 0; k < order.length; k++) {
        await advanceTo(k * 220 + 110);
        expect(
          tileOpacity(tester, order[k]),
          greaterThan(0),
          reason: '${order[k].name} has started',
        );
        if (k + 1 < order.length) {
          expect(
            tileOpacity(tester, order[k + 1]),
            0,
            reason: '${order[k + 1].name} has not',
          );
        }
      }

      // By now the total has finished its 1.1 s count-up.
      expect(textOf(tester, 'card-total'), '12,480');
      expect(splitBar(tester), 1);
      expect(tester.hasRunningAnimations, isTrue);

      await advanceTo(2400);
      expect(tester.hasRunningAnimations, isTrue, reason: 'not done at 2.4 s');
      await advanceTo(2500);
      // Every value is final at 2.5 s (checked below); the controller reports
      // "completed" on the first frame after its duration.
      expect(textOf(tester, 'value-word'), '88 مرة');
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, isFalse, reason: 'done at 2.5 s');
      expect(
        tester.state<ResultScreenState>(find.byType(ResultScreen)).isRevealed,
        isTrue,
      );
      expect(Reveal.total, const Duration(milliseconds: 2500));

      // Final state: every tile in place, every value exact.
      for (final tile in order) {
        expect(tileOpacity(tester, tile), 1, reason: tile.name);
      }
      expect(textOf(tester, 'card-total'), '12,480');
      expect(textOf(tester, 'card-media'), '586');
      expect(textOf(tester, 'value-streak'), '47 يومًا');
      expect(textOf(tester, 'value-laughs'), '1,204');
      expect(textOf(tester, 'value-voice'), '312');
      expect(textOf(tester, 'value-starts'), 'سارة');
      expect(textOf(tester, 'value-silent'), '3 فقط');
      expect(textOf(tester, 'value-word'), '88 مرة');
      expect(textOf(tester, 'card-fastest-name'), 'سارة');
      expect(textOf(tester, 'card-fastest-share'), '97% خلال ساعة');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the count-up eases out: fast first, slower near the end', (
      tester,
    ) async {
      await pumpResult(tester, viewOf(sampleResult()));
      final seen = <int>[];
      for (var i = 0; i < 11; i++) {
        seen.add(digitsOf(textOf(tester, 'card-total')));
        await tester.pump(const Duration(milliseconds: 110));
      }
      expect(seen.first, 0);
      expect(seen.last, 12480);
      for (var i = 1; i < seen.length; i++) {
        expect(seen[i], greaterThanOrEqualTo(seen[i - 1]), reason: 'step $i');
      }
      expect(
        seen[5],
        greaterThan(12480 ~/ 2),
        reason: 'more than half way at half time',
      );
      expect(seen[2] - seen[1], greaterThan(seen[9] - seen[8]));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a tile slides up into place with a slight bounce', (
      tester,
    ) async {
      await pumpResult(tester, viewOf(sampleResult()));
      final tile = find.byKey(const ValueKey('tile-messages'));
      final start = tester.getTopLeft(tile).dy;
      var lowest = start;
      var highest = start;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final y = tester.getTopLeft(tile).dy;
        if (y < highest) highest = y;
        if (y > lowest) lowest = y;
      }
      await tester.pump(const Duration(seconds: 3));
      final rest = tester.getTopLeft(tile).dy;
      expect(start, greaterThan(rest), reason: 'starts below its place');
      expect(highest, lessThan(rest), reason: 'overshoots slightly');
      expect(
        rest - highest,
        lessThan((start - rest) * 0.25),
        reason: 'only slightly',
      );
    });

    testWidgets('re-opening the same result shows the final state at once', (
      tester,
    ) async {
      final memory = RevealMemory();
      await pumpResult(tester, viewOf(sampleResult(), reveal: memory));
      expect(textOf(tester, 'card-total'), '0');
      await tester.pump(const Duration(seconds: 3));
      expect(memory.played, isTrue);

      await pumpResult(tester, viewOf(sampleResult(), reveal: memory));
      expect(textOf(tester, 'card-total'), '12,480');
      expect(textOf(tester, 'value-streak'), '47 يومًا');
      expect(splitBar(tester), 1);
      expect(tileOpacity(tester, TileId.fastest), 1);
      expect(tester.hasRunningAnimations, isFalse);
      expect(
        tester.state<ResultScreenState>(find.byType(ResultScreen)).isRevealed,
        isTrue,
      );
    });

    testWidgets('leaving half way still counts as the first open', (
      tester,
    ) async {
      final memory = RevealMemory();
      await pumpResult(tester, viewOf(sampleResult(), reveal: memory));
      await tester.pump(const Duration(milliseconds: 600));
      await pumpResult(tester, viewOf(sampleResult(), reveal: memory));
      expect(textOf(tester, 'card-total'), '12,480');
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion: no animation, final state at once', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final view = viewOf(sampleResult());
      await pumpResult(tester, view);
      expect(textOf(tester, 'card-total'), '12,480');
      expect(textOf(tester, 'value-word'), '88 مرة');
      expect(splitBar(tester), 1);
      expect(tileOpacity(tester, TileId.messages), 1);
      expect(tester.hasRunningAnimations, isFalse);
      expect(view.reveal.played, isTrue);
    });

    test('timeline: every start is 220 ms apart and all ends by 2.5 s', () {
      // Times are fractions of the total, which are not exact in binary, so
      // the end of a span is checked one millisecond past it.
      double at(int ms) => ms / Reveal.total.inMilliseconds;
      for (var k = 0; k < 9; k++) {
        expect(Reveal.opacity(k, at(k * 220)), 0);
        expect(Reveal.opacity(k, at(k * 220 + 1)), greaterThan(0));
        expect(Reveal.opacity(k, at(k * 220 + 421)), 1);
        expect(Reveal.offset(k, at(k * 220)), Reveal.slide);
        expect(Reveal.offset(k, at(k * 220 + 421)), 0);
        expect(Reveal.count(k, at(k * 220)), 0);
        expect(Reveal.count(k, 1), 1);
      }
      expect(Reveal.count(0, at(1101)), 1, reason: 'about 1.1 s');
      expect(Reveal.count(0, at(1000)), lessThan(1));
      expect(
        Reveal.count(7, at(2400)),
        lessThan(1),
        reason: 'late tiles finish with the animation',
      );
      expect(Reveal.shown(12480, 0), 0);
      expect(Reveal.shown(12480, 1), 12480);
      expect(Reveal.shown(3, 0.5), 2);
    });
  });

  group('bottom sheets', () {
    testWidgets('every tile opens its sheet with sentences and bars', (
      tester,
    ) async {
      final view = viewOf(
        sampleResult(),
        reveal: RevealMemory()..played = true,
      );
      await pumpResult(tester, view);
      final card = buildCardData(view.result, view.people, ar);
      expect(find.byType(DetailSheet), findsNothing);

      for (final tile in card.revealOrder) {
        final expected = buildSheet(tile, view.result, view.people, ar);
        await tapKey(tester, 'tile-${tile.name}');
        await tester.pumpAndSettle();
        expect(find.byType(DetailSheet), findsOneWidget, reason: tile.name);
        expect(textOf(tester, 'sheet-title'), expected.title);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('sheet-headline')))
              .data,
          expected.headline,
        );
        for (var i = 0; i < expected.rows.length; i++) {
          expect(textOf(tester, 'sheet-value-$i'), expected.rows[i].value);
          for (var d = 0; d < expected.rows[i].details.length; d++) {
            expect(
              tester
                  .widget<Text>(find.byKey(ValueKey('sheet-detail-$i-$d')))
                  .data,
              expected.rows[i].details[d],
            );
          }
          expect(
            tester
                .widget<FractionallySizedBox>(
                  find.byKey(ValueKey('sheet-bar-$i')),
                )
                .widthFactor,
            closeTo(expected.rows[i].fraction, 1e-9),
          );
        }
        for (var i = 0; i < expected.notes.length; i++) {
          expect(
            tester.widget<Text>(find.byKey(ValueKey('sheet-note-$i'))).data,
            expected.notes[i],
          );
        }
        expect(tester.takeException(), isNull, reason: tile.name);

        await tapKey(tester, 'sheet-close');
        await tester.pumpAndSettle();
        expect(find.byType(DetailSheet), findsNothing, reason: tile.name);
      }
    });

    testWidgets('the untyped card opens the most-active-day sheet', (
      tester,
    ) async {
      await pumpResult(
        tester,
        viewOf(untypedSample(), reveal: RevealMemory()..played = true),
      );
      expect(find.byKey(const ValueKey('tile-voice')), findsNothing);
      await tapKey(tester, 'tile-mostActiveDay');
      await tester.pumpAndSettle();
      expect(textOf(tester, 'sheet-title'), 'أكثر يوم نشاطًا');
      expect(textOf(tester, 'sheet-headline'), '14 فبراير');
      expect(
        textOf(tester, 'sheet-note-0'),
        'وصلتم إلى 612 رسالة في يوم واحد!',
      );
      await tapKey(tester, 'sheet-close');
      await tester.pumpAndSettle();

      await tapKey(tester, 'tile-media');
      await tester.pumpAndSettle();
      expect(textOf(tester, 'sheet-title'), 'الوسائط');
      expect(find.byKey(const ValueKey('sheet-note-1')), findsOneWidget);
    });

    testWidgets('sheets in English, and a long list scrolls instead of '
        'overflowing', (tester) async {
      final many = [
        for (var m = 1; m <= 12; m++)
          SilentRange(
            '2026-${'$m'.padLeft(2, '0')}-03',
            '2026-${'$m'.padLeft(2, '0')}-09',
            7,
          ),
      ];
      await pumpResult(
        tester,
        viewOf(
          sampleResult(silent: many, word: 'good morning'),
          people: englishPeople,
          reveal: RevealMemory()..played = true,
        ),
        language: 'en',
        size: const Size(320, 568),
      );
      await tapKey(tester, 'tile-silent');
      await tester.pumpAndSettle();
      expect(textOf(tester, 'sheet-title'), 'Days without messages');
      expect(textOf(tester, 'sheet-headline'), '84 days');
      expect(
        textOf(tester, 'sheet-note-0'),
        startsWith('3–9 January (7 days)'),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('what is on the card', () {
    testWidgets('the hint line is on the screen but outside the card', (
      tester,
    ) async {
      await pumpResult(
        tester,
        viewOf(sampleResult(), reveal: RevealMemory()..played = true),
      );
      final state = tester.state<ResultScreenState>(find.byType(ResultScreen));
      final card = find.byKey(state.cardKey);
      expect(card, findsOneWidget);
      expect(tester.widget(card), isA<RepaintBoundary>());
      expect(find.text('اضغط على أي خانة لترى تفاصيلها'), findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text('اضغط على أي خانة لترى تفاصيلها'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: card, matching: find.byType(SummaryCard)),
        findsOneWidget,
      );
      // The card keeps its fixed 360x640 canvas, whatever the screen size.
      expect(tester.renderObject<RenderBox>(card).size, cardCanvasSize);
    });

    testWidgets('the card is 9:16 and fits small and large screens', (
      tester,
    ) async {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(412, 915),
        Size(800, 1280),
      ]) {
        for (final language in ['ar', 'en']) {
          await pumpResult(
            tester,
            viewOf(
              sampleResult(),
              people: language == 'ar' ? arabicPeople : englishPeople,
              reveal: RevealMemory()..played = true,
            ),
            language: language,
            size: size,
          );
          expect(tester.takeException(), isNull, reason: '$size $language');
          final state = tester.state<ResultScreenState>(
            find.byType(ResultScreen),
          );
          final shown = tester.getSize(
            find
                .ancestor(
                  of: find.byKey(state.cardKey),
                  matching: find.byType(AspectRatio),
                )
                .first,
          );
          expect(shown.width / shown.height, closeTo(9 / 16, 0.002));
          expect(shown.width, lessThanOrEqualTo(size.width));
          expect(shown.height, lessThan(size.height));
        }
      }
    });

    testWidgets('without the strip and the word the layout stays filled', (
      tester,
    ) async {
      await pumpResult(
        tester,
        viewOf(
          sampleResult(fastest: false, word: null),
          reveal: RevealMemory()..played = true,
        ),
      );
      expect(find.byKey(const ValueKey('tile-fastest')), findsNothing);
      expect(find.byKey(const ValueKey('tile-word')), findsNothing);
      expect(find.text('الأسرع ردًا'), findsNothing);

      // The two tiles of the second row share the full width.
      final starts = tester.getSize(find.byKey(const ValueKey('tile-starts')));
      final silent = tester.getSize(find.byKey(const ValueKey('tile-silent')));
      final streak = tester.getSize(find.byKey(const ValueKey('tile-streak')));
      expect(starts.width, closeTo(silent.width, 0.01));
      expect(starts.width, greaterThan(streak.width * 1.4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tiles are taller without the strip: the card stays balanced', (
      tester,
    ) async {
      Future<double> messagesHeight(AnalysisResult r) async {
        await pumpResult(
          tester,
          viewOf(r, reveal: RevealMemory()..played = true),
        );
        return tester
            .getSize(find.byKey(const ValueKey('tile-messages')))
            .height;
      }

      final withStrip = await messagesHeight(sampleResult());
      final without = await messagesHeight(sampleResult(fastest: false));
      expect(without, greaterThan(withStrip * 1.1));
    });
  });
}
