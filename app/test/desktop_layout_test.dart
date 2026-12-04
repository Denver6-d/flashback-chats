// The website's layouts by the width of the window: a phone, the phone layout
// in the middle of a wider page, and the desktop layout. The Android app has
// only the first (desktop_test.dart).
import 'package:flashback/app.dart';
import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/features/guide_instagram/instagram_guide_screen.dart';
import 'package:flashback/features/guide_whatsapp/whatsapp_guide_screen.dart';
import 'package:flashback/features/home/home_desktop.dart';
import 'package:flashback/features/home/home_screen.dart';
import 'package:flashback/features/pick_conversation/pick_conversation_screen.dart';
import 'package:flashback/features/result/card_marks.dart';
import 'package:flashback/features/result/detail_sheet.dart';
import 'package:flashback/features/result/details_pane.dart';
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback/widgets/app_layout.dart';
import 'package:flashback/widgets/common.dart';
import 'package:flashback/widgets/phone_column.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';
import 'support/pump.dart';
import 'support/sample_results.dart';

const desktops = [Size(1366, 768), Size(1920, 1080)];
const languages = ['ar', 'en'];

/// The website in a window of [size].
Future<FakeServices> pumpSite(
  WidgetTester tester,
  Widget? home, {
  required Size size,
  String language = 'ar',
  FakeServices? fake,
}) async {
  final services = fake ?? FakeServices(website: true);
  await pumpInApp(
    tester,
    home,
    language: language,
    size: size,
    services: services.services,
  );
  return services;
}

HomeScreen home() => HomeScreen(onInstagram: () {}, onWhatsApp: () {});

PickConversationScreen conversations([List<int>? opened]) =>
    PickConversationScreen(
      conversations: [
        for (var i = 0; i < 30; i++)
          IgConversation(
            id: i,
            name: 'سارة مثال $i',
            isGroup: i == 2,
            isDeletedAccount: false,
            isIncomplete: false,
            bytes: 100000 - i,
          ),
      ],
      onSelect: (_, c, _) async => opened?.add(c.id),
    );

SetupScreen setup() => SetupScreen(
  session: ChatSession(
    runner: InProcessRunner(),
    inspection: const ChatInspection(
      source: ChatSource.whatsapp,
      participants: ['Mohammed Abdulrahman', 'سارة'],
      firstDate: '2026-03-01',
      lastDate: '2026-03-12',
      days: 12,
      messages: 48,
      mediaTyping: MediaTyping.none,
      platform: 'android',
      warnings: [],
    ),
  ),
  onSubmit: (_, _, _) async {},
);

AnalyzingScreen analyzing({VoidCallback? onCancel}) => AnalyzingScreen(
  progress: ValueNotifier(
    const AnalyzingProgress(AnalyzingStage.counting, done: 50, total: 100),
  ),
  onCancel: onCancel ?? () {},
);

ResultScreen result({AnalysisResult? of, bool played = true}) => ResultScreen(
  view: viewOf(of ?? sampleResult(), reveal: RevealMemory()..played = played),
);

Map<String, Widget Function()> screens() => {
  'home': home,
  'instagram guide': () => InstagramGuideScreen(onPickFiles: (_, _) async {}),
  'whatsapp guide': () => WhatsAppGuideScreen(onPickFile: (_, _) async {}),
  'conversations': conversations,
  'setup': setup,
  'analysing': analyzing,
  'result': result,
  for (final kind in ErrorKind.values)
    'error ${kind.name}': () => ErrorScreen(kind: kind, onAction: (_) {}),
};

Rect rectOf(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  return Rect.fromPoints(
    box.localToGlobal(Offset.zero),
    box.localToGlobal(box.size.bottomRight(Offset.zero)),
  );
}

Rect keyRect(WidgetTester tester, String key) =>
    rectOf(tester, find.byKey(ValueKey(key)));

Color pageColor(WidgetTester tester) =>
    tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;

AppLayout layoutOf(WidgetTester tester, Type screen) =>
    AppLayout.of(tester.element(find.byType(screen)));

CardMarksPainter marks(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(find.byKey(const ValueKey('card-marks')))
            .painter!
        as CardMarksPainter;

/// Waits for the shared image to be rendered.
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

void main() {
  group('the layout switches with the width of the window', () {
    for (final (width, layout) in const [
      (480.0, AppLayout.phone),
      (481.0, AppLayout.column),
      (540.0, AppLayout.column),
      (599.0, AppLayout.column),
      (600.0, AppLayout.column),
      (1023.0, AppLayout.column),
      (1024.0, AppLayout.desktop),
    ]) {
      testWidgets('$width: ${layout.name}', (tester) async {
        final size = Size(width, 900);
        await pumpSite(tester, home(), size: size);
        expect(layoutOf(tester, HomeScreen), layout);
        final desktop = layout == AppLayout.desktop;
        expect(
          find.byType(HomeDesktop),
          desktop ? findsOneWidget : findsNothing,
        );
        final screen = tester.getRect(find.byType(HomeScreen));
        final ig = keyRect(tester, 'home-instagram');
        if (layout == AppLayout.phone) {
          // As before: a column of phone width on the dark backdrop.
          expect(screen.width, maxAppWidth);
        } else {
          // The page is the whole window, so nothing beside the content has
          // another colour.
          expect(screen, Offset.zero & size);
        }
        if (!desktop) {
          expect(ig.width, maxAppWidth - 48);
          expect(ig.center.dx, width / 2);
        }

        await pumpSite(tester, result(), size: size);
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.byType(DetailsPane),
          desktop ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const ValueKey('result-hint')),
          desktop ? findsNothing : findsOneWidget,
        );
        expect(
          pageColor(tester),
          layout == AppLayout.phone ? FbColors.backdrop : FbColors.background,
        );
        await tester.tap(find.byKey(const ValueKey('tile-laughs')));
        await tester.pumpAndSettle();
        expect(
          find.byType(DetailSheet),
          desktop ? findsNothing : findsOneWidget,
        );
        if (layout == AppLayout.column) {
          final sheet = tester.getRect(find.byType(DetailSheet));
          expect(sheet.width, maxAppWidth);
          expect(sheet.center.dx, width / 2);
          // What dims the page behind the sheet covers all of it.
          expect(
            tester.getSize(find.byType(ModalBarrier).last),
            size,
            reason: 'no column edges while a sheet is open',
          );
        }

        await pumpSite(tester, conversations(), size: size);
        final row = keyRect(tester, 'chat-0');
        expect(row.center.dx, width / 2);
        expect(row.width, desktop ? desktopListWidth : maxAppWidth - 48);

        await pumpSite(tester, analyzing(), size: size);
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          keyRect(tester, 'analyzing-percent').center.dx,
          closeTo(width / 2, 0.5),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('$width on Android: always the phone layout', (tester) async {
        await pumpInApp(tester, result(), size: Size(width, 900));
        await tester.pump(const Duration(seconds: 1));
        expect(layoutOf(tester, ResultScreen), AppLayout.phone);
        expect(tester.getSize(find.byType(ResultScreen)).width, maxAppWidth);
        expect(find.byType(DetailsPane), findsNothing);
        expect(find.byKey(const ValueKey('card-marks')), findsNothing);
        expect(pageColor(tester), FbColors.backdrop);
        expect(
          tester
              .widget<ColoredBox>(
                find
                    .descendant(
                      of: find.byType(PhoneColumn),
                      matching: find.byType(ColoredBox),
                    )
                    .first,
              )
              .color,
          FbColors.backdrop,
        );
      });
    }

    testWidgets('only the platform decides, not the window', (tester) async {
      for (final width in [320.0, 1024.0, 4000.0]) {
        await pumpInApp(tester, home(), size: Size(width, 900));
        expect(layoutOf(tester, HomeScreen), AppLayout.phone);
      }
    });
  });

  for (final language in languages) {
    for (final size in const [
      Size(600, 900),
      Size(1023, 700),
      Size(1024, 480),
      Size(1024, 768),
      Size(1366, 650),
      ...desktops,
      Size(2560, 1440),
    ]) {
      testWidgets('every screen is whole in its page, $size $language', (
        tester,
      ) async {
        for (final MapEntry(key: name, value: build) in screens().entries) {
          await pumpSite(tester, build(), size: size, language: language);
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull, reason: name);
          final layout = AppLayout.ofWebsite(size.width);
          for (final element in find.byType(RichText).evaluate()) {
            final box = element.renderObject! as RenderBox;
            final rect = MatrixUtils.transformRect(
              box.getTransformTo(null),
              Offset.zero & box.size,
            );
            final reason = '$name: ${element.widget}';
            expect(rect.left, greaterThanOrEqualTo(0), reason: reason);
            expect(rect.right, lessThanOrEqualTo(size.width), reason: reason);
            if (layout == AppLayout.column) {
              expect(
                (rect.center.dx - size.width / 2).abs(),
                lessThan(maxAppWidth / 2),
                reason: reason,
              );
            }
          }
        }
      });
    }

    for (final size in desktops) {
      testWidgets('home has two columns, $size $language', (tester) async {
        await pumpSite(tester, home(), size: size, language: language);
        final rtl = language == 'ar';
        final content = keyRect(tester, 'home-content');
        final brand = keyRect(tester, 'home-brand');
        final sources = keyRect(tester, 'home-sources');
        final toggle = keyRect(tester, 'language-toggle');
        expect(content.width, desktopHomeWidth);
        expect(content.center.dx, closeTo(size.width / 2, 0.5));
        expect(content.center.dy, closeTo(size.height / 2, 0.5));
        // The brand is where reading starts.
        expect(
          rtl ? brand.left : sources.left,
          greaterThan(rtl ? sources.right : brand.right),
        );
        // In the top corner where reading ends.
        expect([toggle.top, toggle.height], [20, 44]);
        expect(rtl ? toggle.left : size.width - toggle.right, 40);
        final ig = keyRect(tester, 'home-instagram');
        final wa = keyRect(tester, 'home-whatsapp');
        expect(ig.top, lessThan(wa.top));
        for (final card in [ig, wa]) {
          expect(card.height, greaterThanOrEqualTo(176));
          expect(card.width, sources.width);
        }
        // No scrolling.
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .maxScrollExtent,
          0,
        );
        for (final text
            in rtl
                ? [
                    'حكاية محادثتكم… بالأرقام',
                    'محادثتكم في بطاقة واحدة: من يكتب أكثر، ومن يرد أسرع.',
                    'كيف يعمل؟',
                    'صدّر المحادثة من إنستغرام أو واتساب',
                    'اختر الملف هنا',
                    'شاهد حكايتكم بالأرقام',
                    'كل التحليل يتم على جهازك. لا شيء يُرفع إلى أي مكان.',
                  ]
                : [
                    'The story of your chat… in numbers',
                    'Your chat on one card: who writes more, and who replies '
                        'faster.',
                    'How it works',
                    'Export the chat from Instagram or WhatsApp',
                    'Pick the file here',
                    'See your story in numbers',
                    'All the analysis happens on your device. Nothing is '
                        'uploaded anywhere.',
                  ]) {
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('home-brand')),
              matching: find.text(text),
            ),
            findsOneWidget,
            reason: text,
          );
        }
        final steps = [
          for (var i = 1; i <= 3; i++) keyRect(tester, 'home-step-$i').top,
        ];
        expect(steps, [...steps]..sort());
      });

      testWidgets('result: the card and the pane beside it, $size $language', (
        tester,
      ) async {
        await pumpSite(tester, result(), size: size, language: language);
        await tester.pump(const Duration(seconds: 1));
        final page = Offset.zero & size;
        final card = rectOf(tester, find.byType(SummaryCard));
        final pane = rectOf(tester, find.byType(DetailsPane));
        for (final rect in [card, pane]) {
          expect(page.expandToInclude(rect), page);
        }
        expect(card.height, size.height >= 884 ? 820 : size.height - 64);
        expect(card.width / card.height, closeTo(9 / 16, 0.001));
        expect([pane.top, pane.bottom], [card.top, card.bottom]);
        expect(pane.width, 440);
        // The card is where reading starts, and both are in the middle.
        expect(
          language == 'ar' ? card.left - pane.right : pane.left - card.right,
          closeTo(40, 0.01),
        );
        final both = card.expandToInclude(pane);
        expect(both.center.dx, closeTo(size.width / 2, 0.01));
        expect(both.center.dy, closeTo(size.height / 2, 0.01));
        // The actions are in the pane's header, above the hint.
        final hint = keyRect(tester, 'pane-hint');
        for (final key in [
          'result-share',
          'result-save',
          'result-start-over',
        ]) {
          final button = keyRect(tester, key);
          expect(pane.expandToInclude(button), pane, reason: key);
          expect(button.bottom, lessThan(hint.top), reason: key);
        }
        expect(
          textOf(tester, 'pane-hint'),
          language == 'ar'
              ? 'اضغط على أي خانة في البطاقة لترى تفاصيلها هنا'
              : 'Click any tile on the card to see its details here',
        );
      });
    }

    testWidgets(
      'each tile fills the pane with what its sheet says, $language',
      (tester) async {
        final phrases = Phrases.of(language);
        for (final sample in [sampleResult(), untypedSample()]) {
          final people = language == 'ar' ? arabicPeople : englishPeople;
          Widget screen() => ResultScreen(
            view: viewOf(
              sample,
              people: people,
              reveal: RevealMemory()..played = true,
            ),
          );
          final order = buildCardData(sample, people, phrases).revealOrder;

          // What the phone's sheets say, all texts in order.
          List<String> texts(Type inside) => [
            for (final t in tester.widgetList<Text>(
              find.descendant(
                of: find.descendant(
                  of: find.byType(inside),
                  matching: find.byType(DetailContent),
                ),
                matching: find.byType(Text),
              ),
            ))
              t.data ?? t.textSpan!.toPlainText(),
          ];
          final sheets = <TileId, List<String>>{};
          await pumpInApp(tester, screen(), language: language);
          await tester.pump(const Duration(seconds: 1));
          for (final tile in order) {
            await tester.tap(find.byKey(ValueKey('tile-${tile.name}')));
            await tester.pumpAndSettle();
            sheets[tile] = texts(DetailSheet);
            await tester.tap(find.byKey(const ValueKey('sheet-close')));
            await tester.pumpAndSettle();
          }

          await pumpSite(
            tester,
            screen(),
            language: language,
            size: desktops.first,
          );
          await tester.pump(const Duration(seconds: 1));
          for (final tile in order) {
            await tester.tap(find.byKey(ValueKey('tile-${tile.name}')));
            await tester.pumpAndSettle();
            expect(find.byType(DetailSheet), findsNothing);
            expect(find.byKey(const ValueKey('pane-hint')), findsNothing);
            expect(texts(DetailsPane), sheets[tile], reason: tile.name);
            expect(texts(DetailsPane), isNotEmpty);
            expect(marks(tester).selected, tile);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  }

  testWidgets('the selected tile, and only it, is marked', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSite(tester, result(), size: desktops.first);
    await tester.pump(const Duration(seconds: 1));
    expect(marks(tester).selected, isNull);
    for (final selected in [TileId.streak, TileId.fastest]) {
      await tester.tap(find.byKey(ValueKey('tile-${selected.name}')));
      await tester.pump();
      for (final tile in TileId.values) {
        final finder = find.byKey(ValueKey('tile-${tile.name}'));
        if (finder.evaluate().isEmpty) continue;
        expect(
          tester.getSemantics(finder),
          isSemantics(
            isButton: true,
            hasSelectedState: true,
            isSelected: tile == selected,
          ),
          reason: tile.name,
        );
      }
      // A ring in white around it, outside the tile.
      final tile = keyRect(tester, 'tile-${selected.name}');
      final card = rectOf(tester, find.byType(SummaryCard));
      final scale = card.width / cardCanvasSize.width;
      final around = Rect.fromLTRB(
        (tile.left - card.left) / scale - 2.5,
        (tile.top - card.top) / scale - 2.5,
        (tile.right - card.left) / scale + 2.5,
        (tile.bottom - card.top) / scale + 2.5,
      );
      expect(
        find.byKey(const ValueKey('card-marks')),
        paints
          ..rrect()
          ..something((method, arguments) {
            if (method != #drawRRect) return false;
            final rect = (arguments[0] as RRect).outerRect;
            final paint = arguments[1] as Paint;
            return paint.color == FbColors.white &&
                paint.strokeWidth == 3 &&
                (rect.topLeft - around.topLeft).distance < 0.1 &&
                (rect.bottomRight - around.bottomRight).distance < 0.1;
          }),
      );
    }
    handle.dispose();
  });

  testWidgets('the pane starts each tile at its top', (tester) async {
    await pumpSite(tester, result(), size: const Size(1024, 520));
    await tester.pump(const Duration(seconds: 1));
    final inPane = find.descendant(
      of: find.byType(DetailsPane),
      matching: find.byType(Scrollable),
    );
    await tester.tap(find.byKey(const ValueKey('tile-fastest')));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(inPane).position;
    expect(position.maxScrollExtent, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('tile-messages')));
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(inPane).position.pixels, 0);
  });

  group('the actions in the header', () {
    testWidgets('share and save give the same image, once it is ready', (
      tester,
    ) async {
      final fake = await pumpSite(tester, result(), size: desktops.first);
      await tester.tap(find.byKey(const ValueKey('result-share')));
      await tester.tap(find.byKey(const ValueKey('result-save')));
      await tester.pump();
      expect([fake.sharer.shared, fake.sharer.saved], [isEmpty, isEmpty]);
      final png = await exported(tester);
      await tester.tap(find.byKey(const ValueKey('result-share')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('result-save')));
      await tester.pump();
      expect(fake.sharer.shared.single, png);
      expect(fake.sharer.saved.single, png);
      expect(find.text('احفظ الصورة'), findsOneWidget);
      expect(find.text('شارك'), findsOneWidget);
      expect(find.text('شارك في الستوري'), findsNothing);
    });

    for (final language in languages) {
      for (final canShare in [true, false]) {
        testWidgets('browser can share files: $canShare, $language', (
          tester,
        ) async {
          final fake = FakeServices(website: true);
          fake.sharer.canShare = canShare;
          await pumpSite(
            tester,
            result(),
            size: desktops.first,
            language: language,
            fake: fake,
          );
          final png = await exported(tester);
          FbButton button(String key) =>
              tester.widget<FbButton>(find.byKey(ValueKey(key)));
          expect(
            [button('result-save').label, button('result-start-over').label],
            language == 'ar'
                ? ['احفظ الصورة', 'محادثة أخرى']
                : ['Save the image', 'Another chat'],
          );
          // Saving is the one filled button, above the others.
          final save = keyRect(tester, 'result-save');
          expect(button('result-save').outlineColor, isNull);
          expect(button('result-save').color, FbColors.lime);
          expect(button('result-start-over').outlineColor, isNotNull);
          final again = keyRect(tester, 'result-start-over');
          expect(save.bottom, lessThan(again.top));
          final share = find.byKey(const ValueKey('result-share'));
          if (canShare) {
            expect(
              button('result-share').label,
              language == 'ar' ? 'شارك' : 'Share',
            );
            expect(button('result-share').outlineColor, isNotNull);
            await tester.tap(share);
            await tester.pump();
            expect(fake.sharer.shared.single, png);
          } else {
            expect(share, findsNothing);
            expect([again.left, again.right], [save.left, save.right]);
          }
          await tester.tap(find.byKey(const ValueKey('result-save')));
          await tester.pump();
          expect(fake.sharer.saved.single, png);
        });
      }
    }

    testWidgets('narrower layouts keep sharing to a story, whatever the '
        'browser can', (tester) async {
      for (final size in const [designSize, Size(540, 900), Size(1023, 900)]) {
        for (final canShare in [true, false]) {
          final fake = FakeServices(website: true);
          fake.sharer.canShare = canShare;
          await pumpSite(tester, result(), size: size, fake: fake);
          await tester.pump(const Duration(seconds: 1));
          expect(find.text('شارك في الستوري'), findsOneWidget);
          expect(find.byKey(const ValueKey('result-save')), findsNothing);
        }
      }
    });

    testWidgets('another chat goes back to the start', (tester) async {
      await pumpSite(tester, null, size: desktops.first);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      for (final screen in [conversations(), setup(), result()]) {
        navigator
            .push(MaterialPageRoute<void>(builder: (_) => screen))
            .ignore();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('محادثة أخرى'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeDesktop), findsOneWidget);
      expect(navigator.canPop(), isFalse);
    });

    testWidgets('a notice is not as wide as the page', (tester) async {
      final fake = await pumpSite(tester, result(), size: desktops.first);
      fake.sharer.succeed = false;
      await exported(tester);
      await tester.tap(find.byKey(const ValueKey('result-share')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final notice = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(notice.width, wideSnackBarWidth);
      expect(notice.center.dx, desktops.first.width / 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });

  group('the shared image', () {
    testWidgets('is the same, byte for byte, in every layout', (tester) async {
      for (final sample in [sampleResult(), instagramSample()]) {
        Uint8List? phone;
        for (final size in const [
          designSize,
          Size(800, 900),
          Size(1366, 768),
          Size(1920, 1080),
        ]) {
          await pumpSite(tester, result(of: sample), size: size);
          final png = await exported(tester);
          phone ??= png;
          expect(listEquals(png, phone), isTrue, reason: '$size');
        }
      }
    });

    for (final size in const [Size(800, 900), Size(1366, 768)]) {
      testWidgets('shows no pointer, keyboard or selection, $size', (
        tester,
      ) async {
        await pumpSite(tester, result(), size: size);
        final plain = await exported(tester);

        // Now with the pointer on a tile, the keyboard on another one, and a
        // third one selected, from before the reveal has ended.
        await pumpSite(tester, result(played: false), size: size);
        await tester.pump(const Duration(milliseconds: 2000));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(
          tester.getCenter(find.byKey(const ValueKey('tile-media'))),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(marks(tester).hovered.value, TileId.media);
        expect(marks(tester).focused.value, TileId.messages);
        if (size.width >= desktopBreakpoint) {
          await tester.tap(find.byKey(const ValueKey('tile-laughs')));
          await tester.pump();
          expect(marks(tester).selected, TileId.laughs);
        }
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final png = await exported(tester);
        expect(listEquals(png, plain), isTrue);
      });
    }
  });

  group('pointer and keyboard', () {
    testWidgets('a hand over everything that can be tapped', (tester) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      for (final MapEntry(key: name, value: build) in screens().entries) {
        await pumpSite(tester, build(), size: desktops.last);
        if (name == 'result') await exported(tester);
        await tester.pump(const Duration(seconds: 1));
        final all = find.byType(FbPressable).hitTestable();
        expect(all, findsWidgets, reason: name);
        for (final element in all.evaluate().toList()) {
          if ((element.widget as FbPressable).onTap == null) continue;
          final box = element.renderObject! as RenderBox;
          await mouse.moveTo(box.localToGlobal(box.size.center(Offset.zero)));
          await tester.pump();
          expect(
            RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
            SystemMouseCursors.click,
            reason: '$name: ${element.widget.key}',
          );
        }
        await mouse.moveTo(Offset.zero);
        await tester.pump();
      }
    });

    testWidgets('a button changes under the pointer', (tester) async {
      await pumpSite(tester, home(), size: desktops.first);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      for (final (key, color) in [
        ('home-instagram', FbColors.white.withAlpha(0x24)),
        ('home-whatsapp', FbColors.background.withAlpha(0x24)),
        ('language-toggle', FbColors.white.withAlpha(0x24)),
      ]) {
        final ink = tester.widget<InkWell>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(InkWell),
          ),
        );
        expect(ink.overlayColor!.resolve({WidgetState.hovered}), color);
        expect(
          ink.overlayColor!.resolve({}),
          const Color(0x00000000),
          reason: 'nothing without the pointer',
        );
      }
    });

    testWidgets('the ring follows the Tab key, and Enter opens', (
      tester,
    ) async {
      final opened = <String>[];
      await pumpSite(
        tester,
        HomeScreen(
          onInstagram: () => opened.add('instagram'),
          onWhatsApp: () => opened.add('whatsapp'),
        ),
        size: desktops.first,
      );
      List<Key?> ringed() => [
        for (final e in find.byType(FbPressable).evaluate())
          if (find
              .descendant(
                of: find.byElementPredicate((x) => x == e),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is CustomPaint &&
                      w.foregroundPainter is FocusRingPainter,
                ),
              )
              .evaluate()
              .isNotEmpty)
            e.widget.key ?? (e.findAncestorWidgetOfExactType<Semantics>()?.key),
      ];
      expect(ringed(), isEmpty);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(ringed(), hasLength(1), reason: 'Tab ${i + 1}');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
      }
      // First the language switch, which leaves everything in place.
      expect(opened, ['instagram', 'whatsapp']);
    });

    testWidgets('tiles too: Tab marks them, Enter fills the pane', (
      tester,
    ) async {
      await pumpSite(tester, result(), size: desktops.first);
      await exported(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final first = marks(tester).focused.value;
      expect(first, TileId.messages);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(marks(tester).selected, first);
      expect(find.byType(DetailContent), findsOneWidget);
      // Every tile and every action can be reached.
      // First the whole card, then the pane.
      final seen = <TileId>{TileId.messages};
      for (var i = 0; i < 8; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        seen.add(marks(tester).focused.value!);
      }
      expect(seen, hasLength(9));
      for (final key in ['result-save', 'result-share', 'result-start-over']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(marks(tester).focused.value, isNull);
        expect(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint && w.foregroundPainter is FocusRingPainter,
            ),
          ),
          findsOneWidget,
          reason: key,
        );
      }
    });

    testWidgets('a pointer over a tile marks it', (tester) async {
      await pumpSite(tester, result(), size: desktops.first);
      await tester.pump(const Duration(seconds: 1));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(
        tester.getCenter(find.byKey(const ValueKey('tile-starts'))),
      );
      await tester.pump();
      expect(marks(tester).hovered.value, TileId.starts);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(marks(tester).hovered.value, isNull);
    });
  });

  group('resizing the window', () {
    testWidgets('keeps the search and the list', (tester) async {
      await pumpSite(tester, conversations(), size: desktops.first);
      await tester.enterText(
        find.byKey(const ValueKey('pick-chat-search')),
        'مثال 7',
      );
      await tester.pump();
      for (final size in const [designSize, Size(700, 900), Size(1920, 1080)]) {
        tester.view.physicalSize = size;
        await tester.pump();
        expect(find.text('مثال 7'), findsOneWidget, reason: '$size');
        expect(find.byKey(const ValueKey('chat-7')), findsOneWidget);
        expect(find.byKey(const ValueKey('chat-8')), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('keeps what was typed and chosen in the setup', (tester) async {
      await pumpSite(tester, setup(), size: designSize);
      await tester.enterText(
        find.byKey(const ValueKey('setup-name-0')),
        'Omar',
      );
      await tapKey(tester, 'setup-he-0');
      for (final size in const [Size(1366, 768), Size(700, 900), designSize]) {
        tester.view.physicalSize = size;
        await tester.pump();
        expect(find.text('Omar'), findsOneWidget, reason: '$size');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a sheet gives way to the pane, which shows the same tile', (
      tester,
    ) async {
      await pumpSite(tester, result(), size: const Size(900, 800));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const ValueKey('tile-laughs')));
      await tester.pumpAndSettle();
      final headline = textOf(tester, 'sheet-headline');
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      expect(find.byType(DetailSheet), findsNothing);
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(textOf(tester, 'sheet-headline'), headline);
      expect(marks(tester).selected, TileId.laughs);
      // And back: no selection on the narrower page, the sheet opens again.
      tester.view.physicalSize = const Size(900, 800);
      await tester.pumpAndSettle();
      expect(marks(tester).selected, isNull);
      await tester.tap(find.byKey(const ValueKey('tile-streak')));
      await tester.pumpAndSettle();
      expect(find.byType(DetailSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('during the reveal, the image is still made once', (
      tester,
    ) async {
      await pumpSite(tester, result(played: false), size: designSize);
      await tester.pump(const Duration(seconds: 1));
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final resized = await exported(tester);
      await pumpSite(tester, result(), size: designSize);
      expect(listEquals(await exported(tester), resized), isTrue);
    });
  });

  group('the conversation list on a desktop page', () {
    testWidgets('has taller rows; a group is dimmed and still answers', (
      tester,
    ) async {
      final opened = <int>[];
      await pumpSite(tester, conversations(opened), size: designSize);
      final phone = keyRect(tester, 'chat-0').height;
      await pumpSite(tester, conversations(opened), size: desktops.first);
      expect(keyRect(tester, 'chat-0').height, greaterThan(phone + 12));
      final dim = tester.widget<Opacity>(
        find
            .descendant(
              of: find.byKey(const ValueKey('chat-2')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(dim.opacity, 0.7);
      await tester.tap(find.byKey(const ValueKey('chat-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chat-0')));
      await tester.pumpAndSettle();
      expect(opened, [2, 0]);
    });
  });

  testWidgets('analysing: in the middle of the page, with its cancel button', (
    tester,
  ) async {
    for (final size in desktops) {
      var cancelled = 0;
      await pumpSite(
        tester,
        analyzing(onCancel: () => cancelled++),
        size: size,
      );
      await tester.pump(const Duration(milliseconds: 100));
      final mark = rectOf(tester, find.byType(FbWordmark));
      final cancel = keyRect(tester, 'analyzing-cancel');
      expect(
        (mark.top + cancel.bottom) / 2,
        closeTo(size.height / 2, 1),
        reason: '$size',
      );
      expect(cancel.center.dx, size.width / 2);
      await tester.tap(find.byKey(const ValueKey('analyzing-cancel')));
      expect(cancelled, 1);
    }
    // The clock is the same as on a phone.
    expect(analyzingMinimum, const Duration(seconds: 3));
  });
}
