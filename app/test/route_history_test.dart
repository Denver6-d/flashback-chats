// On the website, Flutter writes a route's name into the browser's history
// when a named route comes on top, and each change makes the browser ask the
// site for its icon again: a request after the file was picked. So no screen
// of the flow has a name; after the start, nothing is written.
import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

void main() {
  late SyntheticFiles files;
  setUp(() => files = SyntheticFiles());
  tearDown(() => files.dispose());

  testWidgets('chat after chat, no route is written into the browser history', (
    tester,
  ) async {
    final written = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        if (call.method == 'routeInformationUpdated') written.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        null,
      ),
    );

    final fake = FakeServices(
      files: [
        files.write('a.txt', inventedChat()),
        files.write('b.txt', inventedChat()),
      ],
    );
    await pumpInApp(tester, null, services: fake.services);
    await tester.pumpAndSettle();
    final atStart = written.length;
    NavigatorState navigator() => tester.state(find.byType(Navigator).first);

    for (var chat = 0; chat < 2; chat++) {
      await tapKey(tester, 'home-whatsapp');
      await tester.pumpAndSettle();
      await tapKey(tester, 'wa-pick');
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
      await tapKey(tester, 'setup-he-0');
      await tapKey(tester, 'setup-she-1');
      await tapKey(tester, 'setup-go');
      await tester.pump();
      await tester.pump(analyzingMinimum + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(ResultScreen), findsOneWidget, reason: 'chat $chat');
      // Back to the start, as "another chat" does.
      navigator().popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
    }

    // The Instagram guide, opened and left.
    await tapKey(tester, 'home-instagram');
    await tester.pumpAndSettle();
    navigator().pop();
    await tester.pumpAndSettle();

    expect(fake.runners, hasLength(2));
    expect(written.skip(atStart), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
