// The WhatsApp flow end to end, with a fake picker and synthetic files:
// pick → inspect → setup → analyse → result.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/guide_whatsapp/whatsapp_guide_screen.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

late SyntheticFiles files;

/// Opens the app and goes to the WhatsApp guide.
Future<void> openGuide(
  WidgetTester tester,
  FakeServices fake, {
  String language = 'ar',
}) async {
  await pumpInApp(tester, null, language: language, services: fake.services);
  await tapKey(tester, 'home-whatsapp');
  await tester.pumpAndSettle();
  expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
}

/// Lets background work finish and the next screen appear. The analysing
/// screen stays at least [analyzingMinimum].
Future<void> finishWork(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(analyzingMinimum + const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

/// Fills the setup screen: he for the first person, she for the second.
Future<void> chooseGenders(WidgetTester tester) async {
  await tapKey(tester, 'setup-he-0');
  await tapKey(tester, 'setup-she-1');
}

void main() {
  setUp(() => files = SyntheticFiles());
  tearDown(() => files.dispose());

  testWidgets('happy path in Arabic, from the home screen to the result', (
    tester,
  ) async {
    final file = files.write(
      'WhatsApp Chat with Omar Test.txt',
      inventedChat(),
    );
    final fake = FakeServices(files: [file]);
    await openGuide(tester, fake);
    expect(fake.picker.clearCalls, 1, reason: 'cache cleared at startup');

    // Picking: the quick inspection has no screen of its own (owner
    // decision, 2 Dec 2026).
    await tapKey(tester, 'wa-pick');
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      expect(find.byType(AnalyzingScreen), findsNothing);
    }
    await tester.pumpAndSettle();
    expect(find.byType(AnalyzingScreen), findsNothing);

    // Setup: names come from the file; the copy was deleted right after the
    // inspection, while it still existed during it.
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(AnalyzingScreen), findsNothing);
    expect(find.text('قبل أن نبدأ'), findsOneWidget);
    expect(find.text('Sara Test'), findsOneWidget);
    expect(find.text('Omar Test'), findsOneWidget);
    expect(fake.picker.discarded.map((f) => f.path), [file.path]);
    expect(File(file.path).existsSync(), isFalse);
    expect(fake.runner.fileExistedAfterInspect, isTrue);

    // He / she is required for both sides.
    await tapKey(tester, 'setup-go');
    expect(find.byKey(const ValueKey('setup-missing')), findsOneWidget);
    expect(fake.runner.analyzeCalls, 0);
    await tapKey(tester, 'setup-he-0');
    await tapKey(tester, 'setup-go');
    expect(fake.runner.analyzeCalls, 0, reason: 'second person not chosen');
    await tapKey(tester, 'setup-she-1');

    await tapKey(tester, 'period-wholeChat');
    await tester.enterText(
      find.byKey(const ValueKey('setup-word')),
      'good morning',
    );
    await tapKey(tester, 'setup-go');
    await tester.pump(); // a new route is offstage for its first frame

    // The analysing screen, once, for at least 3 seconds. The work itself is
    // done at once, but the ring climbs smoothly instead of jumping.
    expect(find.byType(AnalyzingScreen), findsOneWidget);
    expect(find.text('نحلل محادثتكم…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fake.runner.analyzeCalls, 1);
    final early = int.parse(
      textOf(tester, 'analyzing-percent').replaceAll('%', ''),
    );
    expect(early, lessThan(30), reason: 'no jump to 100 %');
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.byType(AnalyzingScreen), findsOneWidget, reason: '2.9 s');
    expect(find.byType(ResultScreen), findsNothing);
    await tester.pump(const Duration(milliseconds: 150));
    expect(textOf(tester, 'analyzing-percent'), '100%');
    expect(textOf(tester, 'analyzing-counter'), '48 / 48');
    await finishWork(tester);

    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.byType(AnalyzingScreen), findsNothing);
    expect(textOf(tester, 'card-total'), '48');
    expect(textOf(tester, 'card-names'), 'Sara Test و Omar Test');
    expect(fake.runner.lastPeriod, Period.wholeChat);
    expect(fake.runner.lastWord, 'good morning');
    expect(fake.runners, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the same flow in English', (tester) async {
    final fake = FakeServices(files: [files.write('chat.txt', inventedChat())]);
    await openGuide(tester, fake, language: 'en');
    expect(find.text('From WhatsApp'), findsOneWidget);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    expect(find.text('Before we start'), findsOneWidget);
    await chooseGenders(tester);
    await tapKey(tester, 'setup-go');
    await tester.pump();
    await tester.pump();
    expect(find.text('Analysing your chat…'), findsOneWidget);
    await finishWork(tester);
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(textOf(tester, 'card-names'), 'Sara Test & Omar Test');
    expect(fake.runner.lastPeriod, Period.lastYear, reason: 'default period');
    expect(fake.runner.lastWord, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nicknames replace the names from the file', (tester) async {
    final fake = FakeServices(files: [files.write('chat.txt', inventedChat())]);
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);

    await tapKey(tester, 'segment-false');
    expect(find.text('Sara Test'), findsNothing);
    await chooseGenders(tester);
    await tapKey(tester, 'setup-go');
    expect(
      find.byKey(const ValueKey('setup-missing')),
      findsOneWidget,
      reason: 'nicknames are still empty',
    );

    await tester.enterText(find.byKey(const ValueKey('setup-name-0')), 'نجمة');
    await tester.enterText(find.byKey(const ValueKey('setup-name-1')), 'قمر');
    await tester.pump();
    // Switching back and forth keeps both sets of names.
    await tapKey(tester, 'segment-true');
    expect(find.text('Sara Test'), findsOneWidget);
    await tapKey(tester, 'segment-false');
    expect(find.text('نجمة'), findsOneWidget);

    await tapKey(tester, 'setup-go');
    await finishWork(tester);
    expect(textOf(tester, 'card-names'), 'نجمة و قمر');
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the picker without a file stays on the guide', (
    tester,
  ) async {
    final fake = FakeServices(files: [null]);
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(find.byType(AnalyzingScreen), findsNothing);
    expect(fake.runners, isEmpty);
    expect(fake.picker.pickCalls, 1);
  });

  testWidgets('the inspection shows its progress inside the pick button', (
    tester,
  ) async {
    final hold = Completer<void>();
    final file = files.write('chat.txt', inventedChat());
    final fake = FakeServices(
      files: [file],
      runnerFactory: () => InProcessRunner(holdInspect: hold),
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(AnalyzingScreen), findsNothing);
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('wa-pick')), findsNothing);
    expect(find.byKey(const ValueKey('wa-preparing')), findsOneWidget);
    expect(find.text('نجهّز الملف…'), findsOneWidget);
    expect(textOf(tester, 'wa-preparing-percent'), '0%');

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(File(file.path).existsSync(), isFalse);
    // Back on the guide, the button is a button again.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wa-pick')), findsOneWidget);
    expect(find.byKey(const ValueKey('wa-preparing')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving the guide while the file is inspected stops it', (
    tester,
  ) async {
    final hold = Completer<void>();
    final file = files.write('chat.txt', inventedChat());
    final fake = FakeServices(
      files: [file],
      runnerFactory: () => InProcessRunner(holdInspect: hold),
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('wa-preparing')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsNothing);
    expect(fake.runner.cancelled, isTrue);
    expect(
      File(file.path).existsSync(),
      isFalse,
      reason: 'the cache copy is deleted on cancel too',
    );

    // Late completion of the cancelled work changes nothing.
    hold.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.byType(ErrorScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the system back button cancels the analysis', (tester) async {
    final hold = Completer<void>();
    final fake = FakeServices(
      files: [files.write('chat.txt', inventedChat())],
      runnerFactory: () => InProcessRunner(holdAnalyze: hold),
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    await chooseGenders(tester);
    await tapKey(tester, 'setup-go');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AnalyzingScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(find.byType(AnalyzingScreen), findsNothing);
    expect(fake.runner.cancelled, isTrue);
  });

  testWidgets('slow work keeps the analysing screen until it is done', (
    tester,
  ) async {
    final hold = Completer<void>();
    final fake = FakeServices(
      files: [files.write('chat.txt', inventedChat())],
      runnerFactory: () => InProcessRunner(holdAnalyze: hold),
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    await chooseGenders(tester);
    await tapKey(tester, 'setup-go');
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(find.byType(AnalyzingScreen), findsOneWidget);
    expect(
      textOf(tester, 'analyzing-percent'),
      '0%',
      reason: 'never ahead of the real progress',
    );
    hold.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsOneWidget);
  });

  testWidgets('cancel while the numbers are counted goes back to the guide', (
    tester,
  ) async {
    final hold = Completer<void>();
    final fake = FakeServices(
      files: [files.write('chat.txt', inventedChat())],
      runnerFactory: () => InProcessRunner(holdAnalyze: hold),
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    await chooseGenders(tester);
    await tapKey(tester, 'setup-go');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AnalyzingScreen), findsOneWidget);
    expect(find.text('نحسب الأرقام'), findsOneWidget);
    expect(textOf(tester, 'analyzing-counter'), '0 / 48');

    await tapKey(tester, 'analyzing-cancel');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.byType(ResultScreen), findsNothing);
    expect(fake.runner.cancelled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving the setup screen frees the chat', (tester) async {
    final fake = FakeServices(files: [files.write('chat.txt', inventedChat())]);
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    expect(fake.runner.cancelled, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(fake.runner.cancelled, isTrue);
  });

  testWidgets('going back from the result and opening it again does not '
      'analyse twice; a new period does', (tester) async {
    final fake = FakeServices(files: [files.write('chat.txt', inventedChat())]);
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    await chooseGenders(tester);
    await tapKey(tester, 'setup-go');
    await finishWork(tester);
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(fake.runner.analyzeCalls, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(fake.runner.cancelled, isFalse, reason: 'the chat is still held');

    await tapKey(tester, 'setup-go');
    expect(find.byType(AnalyzingScreen), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(fake.runner.analyzeCalls, 1, reason: 'same settings: reopened');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapKey(tester, 'period-lastWeek');
    await tapKey(tester, 'setup-go');
    await finishWork(tester);
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(fake.runner.analyzeCalls, 2);
    expect(fake.runner.lastPeriod, Period.lastWeek);
    expect(textOf(tester, 'card-total'), '28', reason: '7 days x 4 messages');
    expect(tester.takeException(), isNull);
  });

  group('files the app cannot use get the matching error screen', () {
    final cases = <String, (String Function(), ErrorKind, String)>{
      'a group': (inventedGroupChat, ErrorKind.group, 'هذه محادثة جماعية'),
      'a one-sided chat': (
        inventedOneSidedChat,
        ErrorKind.oneSided,
        'المحادثة تحتاج شخصين',
      ),
      'a Hijri calendar': (
        inventedHijriChat,
        ErrorKind.calendar,
        'تقويم هاتفك مختلف',
      ),
      'not a chat': (
        () => 'shopping list\nmilk\nbread\n',
        ErrorKind.notAChat,
        'هذا الملف ليس محادثة',
      ),
      'an empty file': (() => '', ErrorKind.notAChat, 'هذا الملف ليس محادثة'),
    };

    cases.forEach((name, c) {
      testWidgets(name, (tester) async {
        final file = files.write('chat.txt', c.$1());
        final fake = FakeServices(files: [file]);
        await openGuide(tester, fake);
        await tapKey(tester, 'wa-pick');
        await finishWork(tester);

        expect(find.byType(ErrorScreen), findsOneWidget);
        expect(tester.widget<ErrorScreen>(find.byType(ErrorScreen)).kind, c.$2);
        expect(find.text(c.$3), findsOneWidget);
        expect(find.byType(AnalyzingScreen), findsNothing);
        expect(find.byType(SetupScreen), findsNothing);
        expect(File(file.path).existsSync(), isFalse);
        expect(fake.runner.cancelled, isTrue, reason: 'runner released');
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('a damaged zip', (tester) async {
      final bytes = Uint8List.fromList([
        0x50,
        0x4B,
        0x03,
        0x04,
        ...List<int>.filled(200, 0x41),
      ]);
      final fake = FakeServices(files: [files.writeBytes('chat.zip', bytes)]);
      await openGuide(tester, fake);
      await tapKey(tester, 'wa-pick');
      await finishWork(tester);
      expect(
        tester.widget<ErrorScreen>(find.byType(ErrorScreen)).kind,
        ErrorKind.notAChat,
      );
    });

    testWidgets('a file that cannot be opened', (tester) async {
      final file = files.write('chat.txt', inventedChat());
      File(file.path).deleteSync();
      final fake = FakeServices(files: [file]);
      await openGuide(tester, fake);
      await tapKey(tester, 'wa-pick');
      await finishWork(tester);
      expect(
        tester.widget<ErrorScreen>(find.byType(ErrorScreen)).kind,
        ErrorKind.unexpected,
      );
      expect(find.text('حدث خطأ غير متوقع'), findsOneWidget);
    });

    testWidgets('a picker failure', (tester) async {
      final fake = FakeServices()..picker.failWith = Exception('picker broke');
      await openGuide(tester, fake);
      await tapKey(tester, 'wa-pick');
      await tester.pumpAndSettle();
      expect(
        tester.widget<ErrorScreen>(find.byType(ErrorScreen)).kind,
        ErrorKind.unexpected,
      );
      expect(fake.runners, isEmpty);
    });
  });

  testWidgets('"pick another chat" returns to the guide', (tester) async {
    final fake = FakeServices(
      files: [files.write('chat.txt', inventedGroupChat())],
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    expect(find.text('اختر محادثة أخرى'), findsOneWidget);
    expect(find.byKey(const ValueKey('error-secondary')), findsNothing);

    await tapKey(tester, 'error-primary');
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(find.byType(ErrorScreen), findsNothing);
    expect(fake.picker.pickCalls, 1);
  });

  testWidgets('"pick another file" opens the picker again, and a good file '
      'then continues to setup', (tester) async {
    final fake = FakeServices(
      files: [
        files.write('notes.txt', 'shopping list\nmilk\n'),
        files.write('chat.txt', inventedChat()),
      ],
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    expect(find.text('هذا الملف ليس محادثة'), findsOneWidget);
    expect(find.text('اختر ملفًا آخر'), findsOneWidget);
    expect(find.text('افتح الدليل'), findsOneWidget);

    await tapKey(tester, 'error-primary');
    await finishWork(tester);
    expect(fake.picker.pickCalls, 2);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(ErrorScreen), findsNothing);
    expect(fake.runners, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('"open the guide" returns to the guide without picking', (
    tester,
  ) async {
    final fake = FakeServices(
      files: [files.write('notes.txt', 'shopping list\n')],
    );
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await finishWork(tester);
    await tapKey(tester, 'error-secondary');
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    expect(fake.picker.pickCalls, 1);
  });

  testWidgets('where picking is not available yet, a notice is shown', (
    tester,
  ) async {
    final fake = FakeServices()..picker.supported = false;
    await openGuide(tester, fake);
    await tapKey(tester, 'wa-pick');
    await tester.pump();
    expect(find.text('اختيار الملف من المتصفح قادم قريبًا.'), findsOneWidget);
    expect(fake.picker.pickCalls, 0);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
