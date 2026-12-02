import 'package:flashback/app.dart';
import 'package:flashback/platform/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// The phone size the designs are drawn at.
const Size designSize = Size(390, 844);

/// Makes the test window a phone of [size] logical pixels.
void usePhone(WidgetTester tester, {Size size = designSize, double dpr = 1}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = size * dpr;
  addTearDown(tester.view.reset);
}

/// Pumps [home] inside the real app shell (theme, localisation, direction).
/// Without [home] the app starts on its real home screen.
Future<void> pumpInApp(
  WidgetTester tester,
  Widget? home, {
  String language = 'ar',
  Size size = designSize,
  AppServices? services,
}) async {
  usePhone(tester, size: size);
  await tester.pumpWidget(
    FlashbackApp(
      key: UniqueKey(),
      services: services ?? FakeServices().services,
      locale: Locale(language),
      home: home,
    ),
  );
  await tester.pump();
}

/// Scrolls the widget with [key] into view and taps it.
Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

/// Plain text of the widget with [key]: the [Text] itself, or every [Text]
/// inside it joined by spaces. The invisible isolate marks around names are
/// removed.
String textOf(WidgetTester tester, String key) {
  final texts = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(Text),
    matchRoot: true,
  );
  return tester
      .widgetList<Text>(texts)
      .map((t) => t.data ?? t.textSpan!.toPlainText())
      .join(' ')
      .replaceAll(RegExp('[\u{2068}\u{2069}]'), '');
}
