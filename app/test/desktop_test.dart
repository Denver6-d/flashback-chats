// On a wide Android screen the app stands in a column of phone width, in the
// middle; on anything narrower nothing changes. (The website has layouts of
// its own there: desktop_layout_test.dart.)
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/features/guide_instagram/instagram_guide_screen.dart';
import 'package:flashback/features/guide_whatsapp/whatsapp_guide_screen.dart';
import 'package:flashback/features/home/home_screen.dart';
import 'package:flashback/features/pick_conversation/pick_conversation_screen.dart';
import 'package:flashback/features/result/detail_sheet.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback/widgets/phone_column.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump.dart';
import 'support/sample_results.dart';

const desktops = [Size(1366, 768), Size(1920, 1080)];

Rect columnOf(Size window) => Rect.fromLTWH(
  (window.width - maxAppWidth) / 2,
  0,
  maxAppWidth,
  window.height,
);

Map<String, Widget Function()> screens() => {
  'home': () => HomeScreen(onInstagram: () {}, onWhatsApp: () {}),
  'instagram guide': () => InstagramGuideScreen(onPickFiles: (_, _) async {}),
  'whatsapp guide': () => WhatsAppGuideScreen(onPickFile: (_, _) async {}),
  'conversations': () => PickConversationScreen(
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
    onSelect: (_, _, _) async {},
  ),
  'setup': () => SetupScreen(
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
  ),
  'result': () => ResultScreen(
    view: viewOf(sampleResult(), reveal: RevealMemory()..played = true),
  ),
  for (final kind in ErrorKind.values)
    'error ${kind.name}': () => ErrorScreen(kind: kind, onAction: (_) {}),
};

void main() {
  for (final window in desktops) {
    group('${window.width.toInt()}x${window.height.toInt()}', () {
      for (final language in ['ar', 'en']) {
        testWidgets('every screen is inside the column, $language', (
          tester,
        ) async {
          final column = columnOf(window);
          for (final MapEntry(key: name, value: build) in screens().entries) {
            await pumpInApp(tester, build(), language: language, size: window);
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull, reason: name);
            // Everything drawn: nothing sticks out to the left or right.
            for (final element in find.byType(RichText).evaluate()) {
              final box = element.renderObject! as RenderBox;
              final rect = box.localToGlobal(Offset.zero) & box.size;
              expect(
                rect.left,
                greaterThanOrEqualTo(column.left),
                reason: '$name: ${element.widget}',
              );
              expect(
                rect.right,
                lessThanOrEqualTo(column.right),
                reason: '$name: ${element.widget}',
              );
            }
            expect(
              MediaQuery.sizeOf(tester.element(find.byType(RichText).first)),
              column.size,
              reason: name,
            );
          }
        });
      }

      testWidgets('the card and the share button are fully visible', (
        tester,
      ) async {
        await pumpInApp(tester, screens()['result']!(), size: window);
        await tester.pump(const Duration(seconds: 1));
        final column = columnOf(window);
        final box = tester.renderObject<RenderBox>(find.byType(SummaryCard));
        final card = Rect.fromPoints(
          box.localToGlobal(Offset.zero),
          box.localToGlobal(box.size.bottomRight(Offset.zero)),
        );
        final share = tester.getRect(
          find.byKey(const ValueKey('result-share')),
        );
        for (final rect in [card, share]) {
          expect(column.expandToInclude(rect), column);
        }
        expect(card.bottom, lessThan(share.top));
        expect(card.width / card.height, closeTo(9 / 16, 0.002));
        expect(card.center.dx, closeTo(window.width / 2, 0.5));
      });

      testWidgets('the home screen needs no scrolling', (tester) async {
        for (final language in ['ar', 'en']) {
          await pumpInApp(
            tester,
            screens()['home']!(),
            language: language,
            size: window,
          );
          final scroll = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          expect(scroll.position.maxScrollExtent, 0, reason: language);
        }
      });

      testWidgets('a sheet opens inside the column', (tester) async {
        await pumpInApp(tester, screens()['result']!(), size: window);
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byKey(const ValueKey('tile-messages')));
        await tester.pumpAndSettle();
        final sheet = tester.getRect(find.byType(DetailSheet));
        final column = columnOf(window);
        expect([sheet.left, sheet.right], [column.left, column.right]);
        expect(sheet.bottom, window.height);
      });
    });
  }

  testWidgets('beside the column there is only the backdrop', (tester) async {
    await pumpInApp(tester, screens()['home']!(), size: desktops.first);
    final box = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(PhoneColumn),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(box.color, FbColors.backdrop);
    expect(tester.getSize(find.byType(PhoneColumn)), desktops.first);
  });

  group('up to the width of the column nothing changes', () {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(412, 915),
      Size(maxAppWidth, 900),
    ]) {
      testWidgets('$size', (tester) async {
        // A phone with a notch and a home indicator.
        tester.view.padding = const FakeViewPadding(
          left: 5,
          top: 47,
          right: 6,
          bottom: 34,
        );
        tester.view.viewPadding = tester.view.padding;
        await pumpInApp(tester, screens()['home']!(), size: size);
        expect(tester.getRect(find.byType(HomeScreen)), Offset.zero & size);
        final outside = MediaQuery.of(tester.element(find.byType(PhoneColumn)));
        final inside = MediaQuery.of(tester.element(find.byType(HomeScreen)));
        expect(inside, outside);
        final clip = tester.widget<ClipRect>(
          find
              .descendant(
                of: find.byType(PhoneColumn),
                matching: find.byType(ClipRect),
              )
              .first,
        );
        expect(clip.clipBehavior, Clip.none);
      });
    }
  });

  testWidgets('a notch beside the column takes no room inside it', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(left: 47, right: 300);
    await pumpInApp(
      tester,
      screens()['home']!(),
      size: const Size(844, 390), // a phone on its side
    );
    final padding = MediaQuery.paddingOf(
      tester.element(find.byType(HomeScreen)),
    );
    expect(padding.left, 0);
    expect(padding.right, 300 - (844 - maxAppWidth) / 2);
  });

  testWidgets('resizing the window keeps the screen and what was typed', (
    tester,
  ) async {
    await pumpInApp(
      tester,
      screens()['conversations']!(),
      size: desktops.first,
    );
    await tester.enterText(
      find.byKey(const ValueKey('pick-chat-search')),
      'مثال 7',
    );
    await tester.pump();
    for (final size in [designSize, desktops.last]) {
      tester.view.physicalSize = size;
      await tester.pump();
      expect(find.text('مثال 7'), findsOneWidget, reason: '$size');
      expect(find.byKey(const ValueKey('chat-7')), findsOneWidget);
      expect(find.byKey(const ValueKey('chat-8')), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
