// Receiving a chat export shared from another app (Android: WhatsApp →
// Export chat → Flashback). The shared file goes through the same flow as a
// picked one: inspect → setup → analyse, with the same cache cleanup.
import 'dart:io';

import 'package:flashback/app.dart';
import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/guide_whatsapp/whatsapp_guide_screen.dart';
import 'package:flashback/features/home/home_screen.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback/platform/picker/picker_io.dart';
import 'package:flashback/platform/share/incoming_shares.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

late SyntheticFiles files;

/// Lets the inspection (or the analysis, with its 3-second minimum) finish.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(analyzingMinimum + const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

/// A copy the way MainActivity writes it: `<cache>/shared_import/<id>/name`.
String sharedPath(String name) =>
    '${files.root.path}/cache/shared_import/1764633600000/$name';

void main() {
  setUp(() => files = SyntheticFiles());
  tearDown(() => files.dispose());

  testWidgets('a share while the app is open goes to setup, like a picked '
      'file', (tester) async {
    final file = files.write(
      'WhatsApp Chat with Omar Test.zip',
      inventedChat(),
    );
    final fake = FakeServices();
    await pumpInApp(tester, null, services: fake.services);
    expect(find.byType(HomeScreen), findsOneWidget);

    fake.shares.send(file);
    for (var i = 0; i < 3; i++) {
      await tester.pump(); // share event, post-frame push, route's first frame
    }
    // The guide is on the stack (the fast inspection may already have
    // covered it with the setup screen).
    expect(
      find.byType(WhatsAppGuideScreen, skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byType(AnalyzingScreen),
      findsNothing,
      reason: 'the quick inspection has no screen of its own',
    );
    await settle(tester);

    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.text('Sara Test'), findsOneWidget);
    expect(fake.picker.pickCalls, 0, reason: 'no picker for a shared file');
    expect(fake.picker.discarded.map((f) => f.path), [file.path]);
    expect(File(file.path).existsSync(), isFalse, reason: 'copy deleted');
    expect(fake.runner.fileExistedAfterInspect, isTrue);

    // And on to the result, exactly as after picking.
    await tapKey(tester, 'setup-he-0');
    await tapKey(tester, 'setup-she-1');
    await tapKey(tester, 'setup-go');
    await settle(tester);
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a share that started the app', (tester) async {
    final file = files.write('chat.txt', inventedChat());
    final fake = FakeServices();
    fake.shares.initial = IncomingShare(file);
    await pumpInApp(tester, null, services: fake.services);
    await settle(tester);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(File(file.path).existsSync(), isFalse);
    // Back from setup lands on the guide, then home.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a share with no usable file shows "not a chat"', (tester) async {
    final fake = FakeServices();
    await pumpInApp(tester, null, services: fake.services);
    fake.shares.send(null);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(ErrorScreen), findsOneWidget);
    expect(find.text('هذا الملف ليس محادثة'), findsOneWidget);
    expect(fake.runners, isEmpty);
    await tapKey(tester, 'error-secondary'); // «افتح الدليل»
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsOneWidget);
  });

  testWidgets('a shared file the app cannot use gets its error screen', (
    tester,
  ) async {
    final file = files.write('chat.txt', inventedGroupChat());
    final fake = FakeServices();
    await pumpInApp(tester, null, services: fake.services);
    fake.shares.send(file);
    await settle(tester);
    expect(find.text('هذه محادثة جماعية'), findsOneWidget);
    expect(File(file.path).existsSync(), isFalse);
    expect(fake.runner.cancelled, isTrue, reason: 'runner released');
  });

  testWidgets('a new share replaces the chat that was open', (tester) async {
    final first = files.write('first.txt', inventedChat());
    final second = files.write('second.txt', inventedChat(days: 5));
    final fake = FakeServices();
    await pumpInApp(tester, null, services: fake.services);
    fake.shares.send(first);
    await settle(tester);
    expect(find.byType(SetupScreen), findsOneWidget);
    final firstRunner = fake.runner;

    fake.shares.send(second);
    await settle(tester);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(fake.runners, hasLength(2));
    expect(firstRunner.cancelled, isTrue, reason: 'the old chat is freed');
    expect(File(second.path).existsSync(), isFalse);
    // Only one guide and one setup screen are on the stack.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a screen opened on its own ignores shares', (tester) async {
    final fake = FakeServices();
    await pumpInApp(
      tester,
      HomeScreen(onInstagram: () {}, onWhatsApp: () {}),
      services: fake.services,
    );
    fake.shares.send(files.write('chat.txt', inventedChat()));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppGuideScreen), findsNothing);
  });

  testWidgets('the Android guide mentions sharing straight to the app', (
    tester,
  ) async {
    await pumpInApp(tester, WhatsAppGuideScreen(onPickFile: (_, _) async {}));
    expect(
      find.text('احفظ الملف أو شاركه مباشرة مع فلاش باك', findRichText: true),
      findsOneWidget,
    );
    await pumpInApp(
      tester,
      WhatsAppGuideScreen(onPickFile: (_, _) async {}),
      language: 'en',
    );
    expect(
      find.text(
        'Save the file, or share it straight to Flashback',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  test('shared copies in the app cache are deleted, nothing else', () {
    expect(isPickerCacheCopy(sharedPath('chat.zip'), android: true), isTrue);
    expect(
      isPickerCacheCopy(
        '/data/user/0/io.github.denver6d.flashback/cache/shared_import/1/x.zip',
        android: true,
      ),
      isTrue,
    );
    expect(
      isPickerCacheCopy('/storage/emulated/0/WhatsApp/chat.zip', android: true),
      isFalse,
    );
  });

  group('the Android channel', () {
    const channel = MethodChannel('io.github.denver6d.flashback/share');

    testWidgets('takes the share that started the app', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'takeInitial'
            ? {'path': '/cache/shared_import/1/chat.zip', 'name': 'chat.zip'}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final share = await ChannelIncomingShares().takeInitial();
      expect(share!.file!.path, '/cache/shared_import/1/chat.zip');
      expect(share.file!.name, 'chat.zip');
    });

    testWidgets('no share, or a platform error, is null', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      expect(await ChannelIncomingShares().takeInitial(), isNull);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'failed'),
      );
      expect(await ChannelIncomingShares().takeInitial(), isNull);
    });

    testWidgets('passes on shares that arrive later, and failures', (
      tester,
    ) async {
      final shares = ChannelIncomingShares();
      final seen = <IncomingShare>[];
      final sub = shares.incoming.listen(seen.add);
      addTearDown(sub.cancel);
      Future<void> send(Object? arguments) =>
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            channel.name,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall('incoming', arguments),
            ),
            (_) {},
          );
      await send({'path': '/cache/shared_import/2/a.txt', 'name': 'a.txt'});
      await send({'error': 'noFile'});
      await send({'error': 'SecurityException'});
      await tester.pump();
      expect(seen, hasLength(3));
      expect(seen[0].file!.path, '/cache/shared_import/2/a.txt');
      expect(seen[1].file, isNull);
      expect(seen[2].file, isNull);
    });
  });

  test('the app still builds with the real services on this platform', () {
    expect(const FlashbackApp(), isA<FlashbackApp>());
  });
}
