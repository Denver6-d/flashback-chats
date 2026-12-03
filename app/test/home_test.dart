import 'dart:convert';
import 'dart:io';

import 'package:flashback/app.dart';
import 'package:flashback/features/home/home_screen.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback/theme/typography.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

void main() {
  testWidgets('home in Arabic: right-to-left, Instagram first', (tester) async {
    var instagram = 0, whatsapp = 0;
    await pumpInApp(
      tester,
      HomeScreen(onInstagram: () => instagram++, onWhatsApp: () => whatsapp++),
    );

    expect(find.text('من أين جاءت المحادثة؟'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(HomeScreen))),
      TextDirection.rtl,
    );
    // Meta renamed the page (owner, 2 Dec 2026).
    expect(find.text('ملف ‎.zip من «تصدير معلوماتك»'), findsOneWidget);
    expect(find.textContaining('تنزيل معلوماتك'), findsNothing);
    // Both phones write a .zip; a .txt works too.
    expect(
      find.text('ملف \u200e.zip أو \u200e.txt من «تصدير الدردشة»'),
      findsOneWidget,
    );
    expect(
      find.text('كل التحليل يتم على جهازك. لا شيء يُرفع إلى أي مكان.'),
      findsOneWidget,
    );

    final ig = tester.getTopLeft(find.byKey(const ValueKey('home-instagram')));
    final wa = tester.getTopLeft(find.byKey(const ValueKey('home-whatsapp')));
    expect(ig.dy, lessThan(wa.dy), reason: 'Instagram is listed first');

    await tester.tap(find.text('إنستغرام'));
    await tester.tap(find.text('واتساب'));
    expect([instagram, whatsapp], [1, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the language toggle switches to English and back', (
    tester,
  ) async {
    await pumpInApp(tester, HomeScreen(onInstagram: () {}, onWhatsApp: () {}));

    await tester.tap(find.byKey(const ValueKey('language-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Where is the chat from?'), findsOneWidget);
    expect(
      find.text('The .zip from “Export your information”'),
      findsOneWidget,
    );
    expect(find.text('The .zip or .txt from “Export chat”'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(HomeScreen))),
      TextDirection.ltr,
    );
    expect(find.text('العربية'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('من أين جاءت المحادثة؟'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic is the fallback for a device in another language', (
    tester,
  ) async {
    usePhone(tester);
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const FlashbackApp());
    await tester.pump();
    expect(find.text('من أين جاءت المحادثة؟'), findsOneWidget);
  });

  testWidgets('an English device starts in English', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const FlashbackApp());
    await tester.pump();
    expect(find.text('Where is the chat from?'), findsOneWidget);
  });

  group('on the website', () {
    Future<FakeLanguage> start(
      WidgetTester tester, {
      required Locale browser,
      Locale initial = const Locale('ar'),
    }) async {
      usePhone(tester);
      tester.platformDispatcher.localesTestValue = [browser];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final language = FakeLanguage(initial: initial);
      await tester.pumpWidget(
        FlashbackApp(services: FakeServices(language: language).services),
      );
      await tester.pump();
      return language;
    }

    testWidgets('Arabic, whatever the browser asks for', (tester) async {
      for (final browser in const [
        Locale('en', 'US'),
        Locale('fr'),
        Locale('ar', 'IQ'),
      ]) {
        await start(tester, browser: browser);
        expect(find.text('من أين جاءت المحادثة؟'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byType(HomeScreen))),
          TextDirection.rtl,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a choice made before is kept', (tester) async {
      final language = await start(
        tester,
        browser: const Locale('ar', 'IQ'),
        initial: const Locale('en'),
      );
      expect(find.text('Where is the chat from?'), findsOneWidget);
      expect(language.saved, isEmpty);
    });

    testWidgets('every switch is remembered, and nothing else', (tester) async {
      final language = await start(tester, browser: const Locale('en', 'US'));
      expect(language.saved, isEmpty);
      await tester.tap(find.byKey(const ValueKey('language-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Where is the chat from?'), findsOneWidget);
      expect(language.saved, const [Locale('en')]);
      await tester.tap(find.byKey(const ValueKey('language-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('من أين جاءت المحادثة؟'), findsOneWidget);
      expect(language.saved, const [Locale('en'), Locale('ar')]);
    });
  });

  testWidgets('home fits a small phone without overflow', (tester) async {
    for (final language in ['ar', 'en']) {
      await pumpInApp(
        tester,
        HomeScreen(onInstagram: () {}, onWhatsApp: () {}),
        language: language,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull, reason: language);
    }
  });

  test('text uses the bundled Rubik font, with the weight on its axis', () {
    final style = rubik(20, weight: FbWeight.black);
    expect(style.fontFamily, 'Rubik');
    expect(style.fontWeight, FontWeight.w900);
    expect(style.fontVariations, const [FontVariation('wght', 900)]);
    expect(style.color, FbColors.text);
  });

  test('the font file and its licence are bundled; nothing is fetched', () {
    expect(File('assets/fonts/Rubik-wght.ttf').existsSync(), isTrue);
    expect(
      File('assets/fonts/OFL.txt').readAsStringSync(),
      contains('SIL Open Font License'),
    );
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('assets/fonts/Rubik-wght.ttf'));
    expect(
      RegExp(r'^\s+google_fonts:', multiLine: true).hasMatch(pubspec),
      isFalse,
    );
  });

  group('copy rule: the app never says it reads or looks at a chat', () {
    for (final name in ['app_ar.arb', 'app_en.arb']) {
      test(name, () {
        final map = jsonDecode(
          File('lib/l10n/$name').readAsStringSync(),
        ) as Map<String, dynamic>;
        final english = RegExp(
          r'\b(read|reads|reading|look at|looks at)\b',
          caseSensitive: false,
        );
        map.forEach((key, value) {
          if (key.startsWith('@') || value is! String) return;
          for (final banned in ['نقرأ', 'نطّلع', 'نطلع', 'قراء', 'يقرأ']) {
            expect(value, isNot(contains(banned)), reason: key);
          }
          expect(english.hasMatch(value), isFalse, reason: '$key: $value');
        });
      });
    }

    test('both languages define the same keys', () {
      Set<String> keys(String name) => (jsonDecode(
        File('lib/l10n/$name').readAsStringSync(),
      ) as Map<String, dynamic>).keys.where((k) => !k.startsWith('@')).toSet();
      expect(keys('app_en.arb'), keys('app_ar.arb'));
    });
  });
}
