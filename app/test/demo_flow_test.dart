// "Try a sample": the chips on the home screen, the way from a chip to the
// card, the badge, the names in the app's language, and the website's
// `?demo=` link. The samples are the app's real ones (assets/demo), analysed
// by the real core.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/demo/demo_chat.dart';
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/features/guide_instagram/instagram_guide_screen.dart';
import 'package:flashback/features/guide_whatsapp/whatsapp_guide_screen.dart';
import 'package:flashback/features/home/home_screen.dart';
import 'package:flashback/features/pick_conversation/pick_conversation_screen.dart';
import 'package:flashback/features/result/detail_sheet.dart';
import 'package:flashback/features/result/details_pane.dart';
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback/platform/demo_link.dart';
import 'package:flashback/platform/platform_io.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback/widgets/common.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';
import 'support/pump.dart';
import 'support/sample_results.dart';

const smallPhone = Size(360, 640);
const tablet = Size(800, 900);
const laptop = Size(1366, 768);
const wideScreen = Size(1920, 1080);

const noFile = {'ar': 'ما عندك ملف؟ جرّب مثالًا', 'en': 'No file? Try a sample'};
const chipLabels = {
  'ar': ['مثال إنستغرام', 'مثال واتساب'],
  'en': ['Instagram sample', 'WhatsApp sample'],
};
const badgeText = {'ar': 'محادثة تجريبية', 'en': 'Sample chat'};
const userNames = {
  'ar': ['المستخدم 1', 'المستخدم 2'],
  'en': ['User 1', 'User 2'],
};

/// The messages on each sample's card.
const totals = {DemoChat.instagram: '3,693', DemoChat.whatsapp: '4,444'};

/// The app on its real home, on a phone (Android) or as the website.
Future<FakeServices> pumpHome(
  WidgetTester tester, {
  Size size = designSize,
  String language = 'ar',
  bool website = false,
  String? demoLink,
  FakeServices? fake,
}) async {
  final services =
      fake ?? FakeServices(website: website, demoLink: demoLink);
  await pumpInApp(
    tester,
    null,
    language: language,
    size: size,
    services: services.services,
  );
  return services;
}

/// Lets the analysis finish and the card appear, reveal included.
Future<void> finishWork(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(analyzingMinimum + const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

Rect rectOfKey(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

/// Every text of [of] that was cut: a line limit it did not fit in.
List<String> clippedTexts(WidgetTester tester, Finder of) => [
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: of, matching: find.byType(RichText)),
  ))
    if (paragraph.didExceedMaxLines) paragraph.text.toPlainText(),
];

Future<Uint8List> exported(WidgetTester tester) async {
  final state = tester.state<ResultScreenState>(find.byType(ResultScreen));
  for (var i = 0; i < 100 && !state.canShare; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(state.canShare, isTrue);
  return state.exportedPng;
}

/// How many pixels of [png] have exactly [color].
Future<int> pixelsOf(WidgetTester tester, Uint8List png, Color color) async {
  final rgba = (await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    return data!.buffer.asUint8List();
  }))!;
  final r = (color.r * 255).round();
  final g = (color.g * 255).round();
  final b = (color.b * 255).round();
  var count = 0;
  for (var i = 0; i < rgba.length; i += 4) {
    if (rgba[i] == r && rgba[i + 1] == g && rgba[i + 2] == b) count++;
  }
  return count;
}

/// What the real core finds in a sample, computed once.
final Map<DemoChat, AnalysisResult> _results = {};

Future<AnalysisResult> resultOf(DemoChat demo) async {
  final cached = _results[demo];
  if (cached != null) return cached;
  final session = AnalysisSession();
  final source = MemoryByteSource(File(demo.asset).readAsBytesSync());
  if (demo == DemoChat.whatsapp) {
    await session.inspect(source);
  } else {
    final list = await session.openInstagram([source]);
    await session.selectConversation(
      list.single.id,
      localTime: (utcMs) => utcMs,
    );
  }
  return _results[demo] = await session.analyze(
    period: Period.wholeChat,
    customWord: demoWord,
  );
}

/// A sample's card as the flow opens it, with the reveal already played.
ResultScreen sampleScreen(AnalysisResult result) => ResultScreen(
  view: ResultView(
    result: result,
    people: [for (final name in result.participants) Person(name, Gender.he)],
    reveal: RevealMemory()..played = true,
    demo: true,
  ),
);

void main() {
  setUpAll(() async {
    for (final demo in DemoChat.values) {
      await resultOf(demo);
    }
  });

  group('the samples on the home screen', () {
    for (final (name, size, website) in const [
      ('phone', designSize, false),
      ('small phone', smallPhone, false),
      ('phone, website', designSize, true),
      ('600 to 1023', tablet, true),
      ('desktop', laptop, true),
      ('wide desktop', wideScreen, true),
    ]) {
      for (final language in const ['ar', 'en']) {
        testWidgets('$name, $language: under the two sources, Instagram '
            'first', (tester) async {
          await pumpHome(
            tester,
            size: size,
            language: language,
            website: website,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('home-samples')),
          );
          await tester.pump();

          expect(find.text(noFile[language]!), findsOneWidget);
          final [instagramLabel, whatsappLabel] = chipLabels[language]!;
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('home-demo-instagram')),
              matching: find.text(instagramLabel),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('home-demo-whatsapp')),
              matching: find.text(whatsappLabel),
            ),
            findsOneWidget,
          );

          // Under both source cards, and above the privacy note on a phone.
          final samples = rectOfKey(tester, 'home-samples');
          final sources = rectOfKey(tester, 'home-whatsapp');
          expect(samples.top, greaterThanOrEqualTo(sources.bottom));
          expect(
            rectOfKey(tester, 'home-instagram').bottom,
            lessThanOrEqualTo(sources.top),
          );
          // As wide as the cards they stand under, at most.
          expect(samples.left, greaterThanOrEqualTo(sources.left - 0.01));
          expect(samples.right, lessThanOrEqualTo(sources.right + 0.01));

          // Instagram first: before the other one in reading order, or on
          // the line above it.
          final instagram = rectOfKey(tester, 'home-demo-instagram');
          final whatsapp = rectOfKey(tester, 'home-demo-whatsapp');
          if (instagram.top == whatsapp.top) {
            if (language == 'ar') {
              expect(instagram.left, greaterThan(whatsapp.right));
            } else {
              expect(instagram.right, lessThan(whatsapp.left));
            }
          } else {
            expect(instagram.bottom, lessThanOrEqualTo(whatsapp.top));
          }

          // Big enough to tap, whole on the page, and nothing is cut.
          for (final chip in [instagram, whatsapp]) {
            expect(chip.height, greaterThanOrEqualTo(44));
            expect(chip.left, greaterThanOrEqualTo(0));
            expect(chip.right, lessThanOrEqualTo(size.width));
          }
          expect(
            clippedTexts(tester, find.byKey(const ValueKey('home-samples'))),
            isEmpty,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the design phone shows the whole home without scrolling', (
      tester,
    ) async {
      for (final language in const ['ar', 'en']) {
        await pumpHome(tester, language: language);
        final scroll = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scroll.position.maxScrollExtent, 0, reason: language);
        expect(
          rectOfKey(tester, 'home-samples').bottom,
          lessThan(designSize.height),
        );
      }
    });

    testWidgets('a home without samples is the home as it was', (tester) async {
      await pumpInApp(
        tester,
        HomeScreen(onInstagram: () {}, onWhatsApp: () {}),
      );
      expect(find.byKey(const ValueKey('home-samples')), findsNothing);
    });
  });

  group('from a chip to the card', () {
    for (final demo in DemoChat.values) {
      for (final language in const ['ar', 'en']) {
        testWidgets('${demo.name}, $language: straight to the analysing '
            'screen, then the card with the badge', (tester) async {
          final fake = await pumpHome(tester, language: language);
          await tapKey(tester, 'home-demo-${demo.name}');
          await tester.pump();

          // No guide, no list of conversations, no setup: only the analysis.
          expect(find.byType(AnalyzingScreen), findsOneWidget);
          expect(find.byType(InstagramGuideScreen), findsNothing);
          expect(find.byType(WhatsAppGuideScreen), findsNothing);
          expect(fake.samplesLoaded, [demo.asset]);
          expect(fake.picker.pickCalls + fake.picker.zipCalls, 0);

          // The same timing rule as for a picked chat: never shorter than
          // the minimum, however fast the work is.
          await tester.pump(
            analyzingMinimum - const Duration(milliseconds: 200),
          );
          expect(find.byType(AnalyzingScreen), findsOneWidget);
          expect(find.byType(ResultScreen), findsNothing);
          expect(find.byKey(const ValueKey('analyzing-counter')), findsOneWidget);

          await finishWork(tester);
          expect(find.byType(ResultScreen), findsOneWidget);
          expect(find.byType(AnalyzingScreen), findsNothing);
          expect(find.byType(PickConversationScreen), findsNothing);
          expect(find.byType(SetupScreen), findsNothing);

          // The real pipeline ran, once, on the whole chat with the word.
          expect(fake.runners, hasLength(1));
          expect(fake.runner.analyzeCalls, 1);
          expect(fake.runner.lastPeriod, Period.wholeChat);
          expect(fake.runner.lastWord, demoWord);
          expect(
            fake.runner.selectCalls,
            demo == DemoChat.instagram ? 1 : 0,
          );
          expect(textOf(tester, 'card-total'), totals[demo]);

          // The badge, and the two people in the app's language.
          expect(textOf(tester, 'card-sample-badge'), badgeText[language]);
          final [user1, user2] = userNames[language]!;
          expect(textOf(tester, 'card-names'), contains(user1));
          expect(textOf(tester, 'card-names'), contains(user2));
          // The first person replies faster in both samples.
          expect(textOf(tester, 'card-fastest-name'), user1);
          if (language == 'en') {
            expect(find.textContaining('المستخدم'), findsNothing);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('leaving the card frees the sample and goes home', (
      tester,
    ) async {
      final fake = await pumpHome(tester);
      await tapKey(tester, 'home-demo-whatsapp');
      await finishWork(tester);
      expect(fake.runner.cancelled, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ResultScreen), findsNothing);
      expect(fake.runner.cancelled, isTrue, reason: 'the chat is freed');

      // And another sample opens from there.
      await tapKey(tester, 'home-demo-instagram');
      await finishWork(tester);
      expect(textOf(tester, 'card-total'), totals[DemoChat.instagram]);
      expect(fake.runners, hasLength(2));
    });

    testWidgets('two quick taps on a chip open one sample', (tester) async {
      final fake = await pumpHome(tester);
      final chip = find.byKey(const ValueKey('home-demo-instagram'));
      await tester.tap(chip);
      await tester.tap(chip);
      await tester.tap(
        find.byKey(const ValueKey('home-demo-whatsapp')),
        warnIfMissed: false,
      );
      await finishWork(tester);
      expect(fake.runners, hasLength(1));
      expect(fake.samplesLoaded, [DemoChat.instagram.asset]);
      expect(textOf(tester, 'card-total'), totals[DemoChat.instagram]);

      // Under the card there is the home, not a second analysing screen.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(AnalyzingScreen), findsNothing);

      // And a sample opens again afterwards.
      await tapKey(tester, 'home-demo-whatsapp');
      await finishWork(tester);
      expect(textOf(tester, 'card-total'), totals[DemoChat.whatsapp]);
    });

    testWidgets('cancel on the analysing screen goes back home', (
      tester,
    ) async {
      final fake = await pumpHome(tester);
      await tapKey(tester, 'home-demo-instagram');
      await tester.pump(const Duration(seconds: 1));
      await tapKey(tester, 'analyzing-cancel');
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(AnalyzingScreen), findsNothing);
      expect(fake.runner.cancelled, isTrue);

      // Nothing appears later.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(ResultScreen), findsNothing);
      expect(find.byType(ErrorScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a sample that cannot be loaded shows the error screen', (
      tester,
    ) async {
      final fake = FakeServices(
        loadSample: (_) async => throw const FormatException('no asset'),
      );
      await pumpHome(tester, fake: fake);
      await tapKey(tester, 'home-demo-instagram');
      await tester.pumpAndSettle();
      expect(find.byType(ErrorScreen), findsOneWidget);
      expect(find.byType(AnalyzingScreen), findsNothing);
      expect(fake.runner.cancelled, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a chat shared meanwhile wins: no sample card over it', (
      tester,
    ) async {
      final files = SyntheticFiles();
      addTearDown(files.dispose);
      final fake = await pumpHome(tester);
      await tapKey(tester, 'home-demo-instagram');
      await tester.pump(const Duration(milliseconds: 500));
      final sample = fake.runner;

      fake.shares.send(files.write('WhatsApp Chat.txt', inventedChat()));
      await finishWork(tester);
      expect(find.byType(SetupScreen), findsOneWidget);
      expect(find.byType(ResultScreen), findsNothing);
      expect(sample.cancelled, isTrue, reason: 'the sample is freed');
      expect(tester.takeException(), isNull);
    });
  });

  group('the badge', () {
    testWidgets('is on the card, inside what is saved and shared', (
      tester,
    ) async {
      final result = await resultOf(DemoChat.instagram);
      await pumpInApp(tester, sampleScreen(result));
      final state = tester.state<ResultScreenState>(find.byType(ResultScreen));
      expect(
        find.descendant(
          of: find.byKey(state.cardKey),
          matching: find.byKey(const ValueKey('card-sample-badge')),
        ),
        findsOneWidget,
      );
      // In the image itself: it has more of the badge's colour than the
      // image of the same numbers as a real chat's card.
      final withBadge = await exported(tester);

      await pumpInApp(
        tester,
        ResultScreen(
          view: ResultView(
            result: result,
            people: const [
              Person('المستخدم 1', Gender.he),
              Person('المستخدم 2', Gender.he),
            ],
            reveal: RevealMemory()..played = true,
          ),
        ),
      );
      expect(find.byKey(const ValueKey('card-sample-badge')), findsNothing);
      final without = await exported(tester);

      final more =
          await pixelsOf(tester, withBadge, FbColors.violetPale) -
          await pixelsOf(tester, without, FbColors.violetPale);
      // A pill of about 70 x 16 design units at three pixels each.
      expect(more, greaterThan(3000));
    });

    testWidgets('a real chat has none: its card data and widgets are '
        'unchanged', (tester) async {
      final data = buildCardData(sampleResult(), arabicPeople, Phrases.of('ar'));
      expect(data.sampleLabel, isNull);
      for (final sample in [sampleResult(), untypedSample(), instagramSample()]) {
        await pumpInApp(
          tester,
          ResultScreen(
            view: viewOf(sample, reveal: RevealMemory()..played = true),
          ),
        );
        expect(find.byKey(const ValueKey('card-sample-badge')), findsNothing);
        expect(find.text('محادثة تجريبية'), findsNothing);
      }
    });

    testWidgets('stands above the logo, at its full size, in both languages', (
      tester,
    ) async {
      for (final demo in DemoChat.values) {
        for (final language in const ['ar', 'en']) {
          await pumpInApp(
            tester,
            sampleScreen(await resultOf(demo)),
            language: language,
          );
          final badge = rectOfKey(tester, 'card-sample-badge');
          final card = tester.getRect(find.byType(SummaryCard));
          final logo = tester.getRect(
            find.descendant(
              of: find.byType(SummaryCard),
              matching: find.byType(FbWordmark),
            ),
          );
          final names = rectOfKey(tester, 'card-names');
          expect(badge.left, greaterThan(card.left), reason: language);
          expect(badge.right, lessThan(card.right), reason: language);
          expect(badge.top, greaterThan(card.top), reason: language);
          expect(badge.bottom, lessThanOrEqualTo(logo.top), reason: language);
          // On the logo's side, clear of the names.
          expect(badge.overlaps(names), isFalse, reason: language);
          // Not scaled down: the same text size as the source's label, 11
          // of the card's 333 units, on a card this wide.
          final scale = card.width / cardDesignSize.width;
          expect(badge.height, greaterThan(14 * scale), reason: language);
          expect(
            clippedTexts(
              tester,
              find.byKey(const ValueKey('card-sample-badge')),
            ),
            isEmpty,
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  group('no name is cut', () {
    for (final demo in DemoChat.values) {
      for (final language in const ['ar', 'en']) {
        for (final (size, website) in const [
          (designSize, false),
          (smallPhone, false),
          (tablet, true),
          (laptop, true),
          (wideScreen, true),
        ]) {
          testWidgets('${demo.name}, $language, $size', (tester) async {
            final result = await resultOf(demo);
            await pumpInApp(
              tester,
              sampleScreen(result),
              language: language,
              size: size,
              services: FakeServices(website: website).services,
            );
            final [user1, user2] = userNames[language]!;

            // On the card: nothing is cut, and the names are whole.
            expect(clippedTexts(tester, find.byType(SummaryCard)), isEmpty);
            expect(textOf(tester, 'card-names'), contains(user1));
            expect(textOf(tester, 'card-names'), contains(user2));
            expect(textOf(tester, 'value-starts'), user2);
            expect(textOf(tester, 'card-fastest-name'), user1);

            // In every tile's details: the bottom sheet, or the pane beside
            // the card on a desktop page.
            final desktop = website && size.width >= 1024;
            final phrases = Phrases.of(language);
            final people = [
              for (final name in userNames[language]!) Person(name, Gender.he),
            ];
            for (final tile in buildCardData(
              result,
              people,
              phrases,
            ).revealOrder) {
              await tapKey(tester, 'tile-${tile.name}');
              await tester.pumpAndSettle();
              final details = find.byType(DetailContent);
              expect(details, findsOneWidget, reason: tile.name);
              expect(
                find.byType(DetailsPane),
                desktop ? findsOneWidget : findsNothing,
              );
              expect(clippedTexts(tester, details), isEmpty, reason: tile.name);
              expect(tester.takeException(), isNull, reason: tile.name);
              final text = [
                for (final t in tester.widgetList<Text>(
                  find.descendant(of: details, matching: find.byType(Text)),
                ))
                  t.data ?? t.textSpan!.toPlainText(),
              ].join('\n');
              // The streak and the silent days belong to both: no names.
              if (tile != TileId.streak && tile != TileId.silent) {
                expect(text, contains(user1), reason: tile.name);
                expect(text, contains(user2), reason: tile.name);
              }
              if (language == 'en') {
                expect(text.contains('المستخدم'), isFalse, reason: tile.name);
              }
              if (!desktop) {
                await tapKey(tester, 'sheet-close');
                await tester.pumpAndSettle();
              }
            }
          });
        }
      }
    }
  });

  group('the website\'s ?demo= link', () {
    for (final demo in DemoChat.values) {
      testWidgets('?demo=${demo.name} opens that sample at once; "another '
          'chat" gives a clean home', (tester) async {
        final fake = await pumpHome(
          tester,
          size: laptop,
          website: true,
          demoLink: demo.name,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AnalyzingScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(fake.samplesLoaded, [demo.asset]);

        await finishWork(tester);
        expect(find.byType(ResultScreen), findsOneWidget);
        expect(textOf(tester, 'card-total'), totals[demo]);
        expect(textOf(tester, 'card-sample-badge'), badgeText['ar']);
        // The address still names the sample while it is shown.
        expect(fake.demoLink.cleared, 0);

        await tapKey(tester, 'result-start-over');
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(ResultScreen), findsNothing);
        expect(fake.demoLink.cleared, 1);
        expect(fake.demoLink.requested, isNull);
        expect(fake.runner.cancelled, isTrue);

        // The home is the plain one: nothing starts by itself again.
        await tester.pump(const Duration(seconds: 5));
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(AnalyzingScreen), findsNothing);
        expect(fake.runners, hasLength(1));
      });
    }

    testWidgets('on a phone, going back clears it too', (tester) async {
      final fake = await pumpHome(tester, website: true, demoLink: 'whatsapp');
      await finishWork(tester);
      expect(find.byType(ResultScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(fake.demoLink.cleared, 1);
    });

    testWidgets('cancelling the analysis clears it too', (tester) async {
      final fake = await pumpHome(tester, website: true, demoLink: 'instagram');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tapKey(tester, 'analyzing-cancel');
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(fake.demoLink.cleared, 1);
    });

    for (final value in const ['', 'tiktok', 'Instagram', 'whatsapp ', '1']) {
      testWidgets('an unknown value ("$value") is ignored', (tester) async {
        final fake = await pumpHome(tester, website: true, demoLink: value);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(AnalyzingScreen), findsNothing);
        expect(fake.runners, isEmpty);
        expect(fake.samplesLoaded, isEmpty);
      });
    }

    test('only these two values name a sample', () {
      expect(DemoChat.fromQuery('instagram'), DemoChat.instagram);
      expect(DemoChat.fromQuery('whatsapp'), DemoChat.whatsapp);
      expect(DemoChat.fromQuery(null), isNull);
      expect(DemoChat.fromQuery('INSTAGRAM'), isNull);
    });

    test('Android has no such link', () {
      final services = createPlatformServices();
      expect(services.demoLink, isA<NoDemoLink>());
      expect(services.demoLink.requested, isNull);
      expect(services.wideLayouts, isFalse);
    });
  });
}
