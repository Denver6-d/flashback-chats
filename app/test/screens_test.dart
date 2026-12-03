// The guide, progress, setup and error screens on their own.
import 'dart:async';

import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/features/guide_instagram/instagram_guide_screen.dart';
import 'package:flashback/features/guide_whatsapp/whatsapp_guide_screen.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback/widgets/fb_icon.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

const smallPhone = Size(320, 568);

ChatInspection inspectionOf(List<String> names) => ChatInspection(
  source: ChatSource.whatsapp,
  participants: names,
  firstDate: '2026-03-01',
  lastDate: '2026-03-12',
  days: 12,
  messages: 48,
  mediaTyping: MediaTyping.none,
  platform: 'android',
  warnings: const [],
);

void main() {
  group('Instagram guide', () {
    testWidgets('shows the three choices and opens the export page', (
      tester,
    ) async {
      final fake = FakeServices();
      await pumpInApp(
        tester,
        InstagramGuideScreen(onPickFiles: (_, _) async {}),
        services: fake.services,
      );
      expect(find.text('من إنستغرام'), findsOneWidget);
      expect(find.text('الرسائل فقط', findRichText: true), findsOneWidget);
      expect(find.text('التنسيق: JSON', findRichText: true), findsOneWidget);
      expect(find.text('أهم خطوة، لا تختر HTML'), findsOneWidget);
      expect(
        find.text('النطاق الزمني: كل الوقت', findRichText: true),
        findsOneWidget,
      );

      await tapKey(tester, 'ig-open-export');
      expect(fake.openedUrls, [instagramExportUrl]);
      expect(instagramExportUrl.host, 'accountscenter.instagram.com');
      expect(tester.takeException(), isNull);
    });

    testWidgets('falls back to the Accounts Center home, then to a notice', (
      tester,
    ) async {
      final fake = FakeServices()..openUrlAnswers.addAll([false, false]);
      await pumpInApp(
        tester,
        InstagramGuideScreen(onPickFiles: (_, _) async {}),
        services: fake.services,
      );
      await tapKey(tester, 'ig-open-export');
      await tester.pump();
      expect(fake.openedUrls, [instagramExportUrl, instagramAccountsCenterUrl]);
      expect(
        find.text(
          'لم نستطع فتح المتصفح. افتح مركز الحسابات من تطبيق إنستغرام.',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('"the file arrived" starts picking, once at a time', (
      tester,
    ) async {
      final hold = Completer<void>();
      var picks = 0;
      await pumpInApp(
        tester,
        InstagramGuideScreen(
          onPickFiles: (_, _) {
            picks++;
            return hold.future;
          },
        ),
      );
      await tapKey(tester, 'ig-pick');
      await tapKey(tester, 'ig-pick');
      expect(picks, 1);
      hold.complete();
      await tester.pumpAndSettle();
      await tapKey(tester, 'ig-pick');
      expect(picks, 2);
    });

    testWidgets('the date range is stressed', (tester) async {
      await pumpInApp(
        tester,
        InstagramGuideScreen(onPickFiles: (_, _) async {}),
      );
      expect(find.text('النطاق الزمني: كل الوقت'), findsOneWidget);
      expect(find.text('لا تتركه على سنة واحدة'), findsOneWidget);
    });
  });

  group('WhatsApp guide', () {
    testWidgets('Android steps by default, iPhone steps after the toggle', (
      tester,
    ) async {
      var picks = 0;
      await pumpInApp(
        tester,
        WhatsAppGuideScreen(onPickFile: (_, _) async => picks++),
      );
      expect(
        find.text('اختر «نقل الدردشة»', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('اختر «بلا وسائط»', findRichText: true), findsOneWidget);
      expect(
        find.text('انزل واختر «تصدير الدردشة»', findRichText: true),
        findsNothing,
      );
      expect(find.textContaining('خصوصية الدردشة المتقدمة'), findsOneWidget);

      await tapKey(tester, 'segment-GuidePhone.iphone');
      expect(
        find.text('انزل واختر «تصدير الدردشة»', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('اختر «بدون وسائط»', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('اختر «نقل الدردشة»', findRichText: true), findsNothing);

      await tapKey(tester, 'wa-pick');
      await tester.pump();
      expect(picks, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the menu dots and the arrow are drawn, not left to a '
        'fallback font', (tester) async {
      for (final language in ['ar', 'en']) {
        await pumpInApp(
          tester,
          WhatsAppGuideScreen(onPickFile: (_, _) async {}),
          language: language,
        );
        final step = find.textContaining(
          language == 'ar' ? 'افتح المحادثة، ثم' : 'Open the chat, then',
          findRichText: true,
        );
        expect(step, findsOneWidget, reason: language);
        final plain = tester.widget<RichText>(step).text.toPlainText();
        expect(plain.contains('\u{22EE}'), isFalse);
        expect(
          plain.contains('\u{2190}') || plain.contains('\u{2192}'),
          isFalse,
        );
        expect(
          find.descendant(of: step, matching: find.byType(FbIcon)),
          findsNWidgets(2),
          reason: language,
        );
      }
    });
  });

  group('progress screen', () {
    Future<ValueNotifier<AnalyzingProgress>> pumpProgress(
      WidgetTester tester,
      AnalyzingProgress initial, {
      String language = 'ar',
      VoidCallback? onCancel,
    }) async {
      final progress = ValueNotifier(initial);
      addTearDown(progress.dispose);
      await pumpInApp(
        tester,
        AnalyzingScreen(progress: progress, onCancel: onCancel ?? () {}),
        language: language,
      );
      return progress;
    }

    testWidgets('shows the real stage and percentage, and no filler text', (
      tester,
    ) async {
      final progress = await pumpProgress(
        tester,
        const AnalyzingProgress(AnalyzingStage.opening),
      );
      expect(find.text('نحلل محادثتكم…'), findsOneWidget);
      expect(find.text('نفتح الملف'), findsOneWidget);
      expect(find.text('نرتّب الرسائل'), findsOneWidget);
      expect(find.text('نحسب الأرقام'), findsOneWidget);
      expect(find.text('كل هذا يحدث على جهازك'), findsOneWidget);
      expect(textOf(tester, 'analyzing-percent'), '0%');
      expect(find.byKey(const ValueKey('analyzing-counter')), findsNothing);

      progress.value = const AnalyzingProgress(
        AnalyzingStage.sorting,
        done: 680,
        total: 1000,
      );
      await tester.pump();
      await tester.pump(analyzingMinimum);
      expect(textOf(tester, 'analyzing-percent'), '68%');
      expect(find.text('فتحنا الملف'), findsOneWidget);
      expect(find.text('نرتّب الرسائل'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('analyzing-counter')),
        findsNothing,
        reason: 'bytes are not shown as a message count',
      );

      progress.value = const AnalyzingProgress(
        AnalyzingStage.counting,
        done: 8412,
        total: 12480,
      );
      await tester.pump();
      await tester.pump(analyzingMinimum);
      expect(textOf(tester, 'analyzing-percent'), '67%');
      expect(textOf(tester, 'analyzing-counter'), '8,412 / 12,480');
      expect(find.text('رتّبنا الرسائل'), findsOneWidget);
      expect(find.text('نحسب الأرقام'), findsOneWidget);

      // Exactly the texts the design has, nothing else.
      final texts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(AnalyzingScreen),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data ?? t.textSpan!.toPlainText())
          .toSet();
      expect(texts, {
        'فلاش باك.',
        '67%',
        '8,412 / 12,480',
        'نحلل محادثتكم…',
        'فتحنا الملف',
        'رتّبنا الرسائل',
        'نحسب الأرقام',
        'كل هذا يحدث على جهازك',
        'إلغاء',
      });
      expect(tester.takeException(), isNull);
    });

    testWidgets('the ring climbs smoothly over 3 seconds and is never ahead '
        'of the real progress', (tester) async {
      final progress = await pumpProgress(
        tester,
        const AnalyzingProgress(AnalyzingStage.counting, done: 0, total: 200),
      );
      int percent() =>
          int.parse(textOf(tester, 'analyzing-percent').replaceAll('%', ''));

      // The work is done at once; the ring still takes 3 seconds.
      progress.value = const AnalyzingProgress(
        AnalyzingStage.counting,
        done: 200,
        total: 200,
      );
      final seen = <int>[];
      for (var ms = 0; ms <= 3000; ms += 250) {
        await tester.pump(const Duration(milliseconds: 250));
        seen.add(percent());
      }
      for (var i = 1; i < seen.length; i++) {
        expect(seen[i], greaterThanOrEqualTo(seen[i - 1]));
        expect(
          seen[i] - seen[i - 1],
          lessThanOrEqualTo(10),
          reason: 'no jumps: about 8 % per quarter second',
        );
      }
      expect(seen.first, lessThan(15));
      expect(seen[5], inInclusiveRange(40, 55), reason: 'half way at 1.5 s');
      expect(seen.last, 100);
      expect(textOf(tester, 'analyzing-counter'), '200 / 200');
    });

    testWidgets('slow work: the ring waits for the real progress', (
      tester,
    ) async {
      final progress = await pumpProgress(
        tester,
        const AnalyzingProgress(AnalyzingStage.counting, done: 30, total: 100),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(textOf(tester, 'analyzing-percent'), '30%');
      await tester.pump(const Duration(seconds: 5));
      expect(
        textOf(tester, 'analyzing-percent'),
        '30%',
        reason: 'never ahead of the real progress',
      );
      progress.value = const AnalyzingProgress(
        AnalyzingStage.counting,
        done: 100,
        total: 100,
      );
      await tester.pump();
      expect(textOf(tester, 'analyzing-percent'), '100%');
    });

    test('shownProgress: the minimum of the real progress and the clock', () {
      Duration ms(int v) => Duration(milliseconds: v);
      expect(analyzingMinimum, const Duration(seconds: 3));
      expect(shownProgress(1, Duration.zero), 0);
      expect(shownProgress(1, ms(1500)), closeTo(0.5, 1e-9));
      expect(shownProgress(0.2, ms(1500)), closeTo(0.2, 1e-9));
      expect(shownProgress(1, ms(3000)), 1);
      expect(shownProgress(1, ms(9000)), 1);
      expect(shownProgress(0.7, ms(9000)), closeTo(0.7, 1e-9));
      expect(shownProgress(0.4, Duration.zero, reducedMotion: true), 0.4);
      for (var t = 0; t <= 4000; t += 100) {
        for (final real in [0.0, 0.1, 0.5, 0.99, 1.0]) {
          expect(shownProgress(real, ms(t)), lessThanOrEqualTo(real));
        }
      }
    });

    testWidgets('cancel button calls back', (tester) async {
      var cancels = 0;
      await pumpProgress(
        tester,
        const AnalyzingProgress(AnalyzingStage.counting, done: 1, total: 4),
        onCancel: () => cancels++,
      );
      await tapKey(tester, 'analyzing-cancel');
      expect(cancels, 1);
    });

    testWidgets('with reduced motion nothing keeps animating', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final progress = await pumpProgress(
        tester,
        const AnalyzingProgress(AnalyzingStage.counting, done: 1, total: 2),
      );
      expect(textOf(tester, 'analyzing-percent'), '50%');
      expect(tester.hasRunningAnimations, isFalse);
      progress.value = const AnalyzingProgress(
        AnalyzingStage.counting,
        done: 2,
        total: 2,
      );
      await tester.pump();
      expect(textOf(tester, 'analyzing-percent'), '100%');
    });

    testWidgets('fits a small phone in both languages', (tester) async {
      for (final language in ['ar', 'en']) {
        final progress = ValueNotifier(
          const AnalyzingProgress(
            AnalyzingStage.counting,
            done: 123456,
            total: 1234567,
          ),
        );
        await pumpInApp(
          tester,
          AnalyzingScreen(progress: progress, onCancel: () {}),
          language: language,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull, reason: language);
      }
    });
  });

  group('error screens', () {
    test('every core error code has a screen', () {
      const expected = {
        FlashbackErrorCode.notWhatsApp: ErrorKind.notAChat,
        FlashbackErrorCode.emptyChat: ErrorKind.emptyChat,
        FlashbackErrorCode.groupChat: ErrorKind.group,
        FlashbackErrorCode.oneSidedChat: ErrorKind.oneSided,
        FlashbackErrorCode.nonGregorianCalendar: ErrorKind.calendar,
        FlashbackErrorCode.corruptZip: ErrorKind.notAChat,
        FlashbackErrorCode.encryptedZip: ErrorKind.protectedZip,
        FlashbackErrorCode.unsupportedZip: ErrorKind.notAChat,
        FlashbackErrorCode.noChatInZip: ErrorKind.notAChat,
        FlashbackErrorCode.ambiguousChatInZip: ErrorKind.notAChat,
        FlashbackErrorCode.notInstagram: ErrorKind.notAChat,
        FlashbackErrorCode.htmlExport: ErrorKind.htmlExport,
        FlashbackErrorCode.missingPart: ErrorKind.missingPart,
      };
      expect(expected.keys.toSet(), FlashbackErrorCode.values.toSet());
      for (final code in FlashbackErrorCode.values) {
        expect(errorKindFor(code), expected[code], reason: code.name);
      }
    });

    const titles = {
      ErrorKind.htmlExport: 'اخترت ملف HTML',
      ErrorKind.group: 'هذه محادثة جماعية',
      ErrorKind.notAChat: 'هذا الملف ليس محادثة',
      ErrorKind.oneSided: 'المحادثة تحتاج شخصين',
      ErrorKind.calendar: 'تقويم هاتفك مختلف',
      ErrorKind.missingPart: 'يبدو أن جزءًا ناقصًا',
      ErrorKind.unsupportedBrowser: 'افتح الموقع في Safari أو Chrome',
      ErrorKind.emptyChat: 'لا رسائل في هذه المحادثة',
      ErrorKind.protectedZip: 'الملف مقفل بكلمة سر',
      ErrorKind.unexpected: 'حدث خطأ غير متوقع',
    };

    for (final kind in ErrorKind.values) {
      testWidgets('${kind.name}: title, buttons, both languages, small phone', (
        tester,
      ) async {
        final actions = <ErrorAction>[];
        await pumpInApp(tester, ErrorScreen(kind: kind, onAction: actions.add));
        expect(find.text(titles[kind]!), findsOneWidget);
        await tapKey(tester, 'error-primary');
        final hasSecondary = find
            .byKey(const ValueKey('error-secondary'))
            .evaluate()
            .isNotEmpty;
        if (hasSecondary) await tapKey(tester, 'error-secondary');
        expect(actions, hasLength(hasSecondary ? 2 : 1));
        expect(tester.takeException(), isNull);

        for (final language in ['ar', 'en']) {
          await pumpInApp(
            tester,
            ErrorScreen(kind: kind, onAction: (_) {}),
            language: language,
            size: smallPhone,
          );
          expect(tester.takeException(), isNull, reason: language);
        }
      });
    }

    testWidgets('the designs\' two-button screens', (tester) async {
      await pumpInApp(
        tester,
        ErrorScreen(kind: ErrorKind.htmlExport, onAction: (_) {}),
      );
      expect(find.text('افتح دليل إنستغرام'), findsOneWidget);
      expect(find.text('اختر ملفًا آخر'), findsOneWidget);
      await pumpInApp(
        tester,
        ErrorScreen(kind: ErrorKind.calendar, onAction: (_) {}),
      );
      expect(find.text('فهمت، سأصدّرها مجددًا'), findsOneWidget);
      expect(find.byKey(const ValueKey('error-secondary')), findsNothing);
    });
  });

  group('setup screen', () {
    Future<List<SetupChoices>> pumpSetup(
      WidgetTester tester,
      List<String> names, {
      String language = 'ar',
      Size size = designSize,
    }) async {
      final submitted = <SetupChoices>[];
      await pumpInApp(
        tester,
        SetupScreen(
          session: ChatSession(
            runner: InProcessRunner(),
            inspection: inspectionOf(names),
          ),
          onSubmit: (_, _, choices) async => submitted.add(choices),
        ),
        language: language,
        size: size,
      );
      return submitted;
    }

    testWidgets('collects names, he/she, period and word', (tester) async {
      final submitted = await pumpSetup(tester, ['علي', 'سارة']);
      expect(find.text('نُظهر الأسماء في البطاقة؟'), findsOneWidget);
      expect(find.text('أي فترة؟'), findsOneWidget);
      for (final label in ['آخر أسبوع', 'آخر شهر', 'آخر سنة', 'كل المحادثة']) {
        expect(find.text(label), findsOneWidget);
      }

      await tapKey(tester, 'setup-she-0');
      await tapKey(tester, 'setup-he-0'); // changing one's mind
      await tapKey(tester, 'setup-she-1');
      await tapKey(tester, 'period-lastMonth');
      await tester.enterText(
        find.byKey(const ValueKey('setup-word')),
        '  صباح الخير ',
      );
      await tapKey(tester, 'setup-go');

      expect(submitted, hasLength(1));
      final c = submitted.single;
      expect([c.people[0].name, c.people[1].name], ['علي', 'سارة']);
      expect([c.people[0].gender.name, c.people[1].gender.name], ['he', 'she']);
      expect(c.period, Period.lastMonth);
      expect(c.customWord, 'صباح الخير');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty word is no word; names can be edited', (
      tester,
    ) async {
      final submitted = await pumpSetup(tester, ['Ali Example', 'Sara']);
      await tester.enterText(find.byKey(const ValueKey('setup-name-0')), 'Ali');
      await tapKey(tester, 'setup-he-0');
      await tapKey(tester, 'setup-she-1');
      await tapKey(tester, 'setup-go');
      expect(submitted.single.customWord, isNull);
      expect(submitted.single.people[0].name, 'Ali');
      expect(submitted.single.period, Period.lastYear);
    });

    testWidgets('an empty name blocks the button', (tester) async {
      final submitted = await pumpSetup(tester, ['Ali', 'Sara']);
      await tapKey(tester, 'setup-he-0');
      await tapKey(tester, 'setup-she-1');
      await tester.enterText(find.byKey(const ValueKey('setup-name-1')), '  ');
      await tapKey(tester, 'setup-go');
      expect(submitted, isEmpty);
      expect(find.byKey(const ValueKey('setup-missing')), findsOneWidget);
    });

    testWidgets('long names from the file are cut to fit the card', (
      tester,
    ) async {
      final long = 'م' * 60;
      final submitted = await pumpSetup(tester, [long, 'Sara 💞.']);
      await tapKey(tester, 'setup-he-0');
      await tapKey(tester, 'setup-she-1');
      await tapKey(tester, 'setup-go');
      expect(submitted.single.people[0].name.characters.length, maxNameLength);
      expect(submitted.single.people[1].name, 'Sara 💞.');
    });

    testWidgets('fits the design size and a small phone, both languages', (
      tester,
    ) async {
      for (final language in ['ar', 'en']) {
        for (final size in [designSize, smallPhone]) {
          await pumpSetup(
            tester,
            ['Mohammed Abdulrahman', 'Fatima Al-Zahraa'],
            language: language,
            size: size,
          );
          expect(tester.takeException(), isNull, reason: '$language $size');
        }
      }
    });
  });
}
