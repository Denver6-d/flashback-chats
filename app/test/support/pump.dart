import 'package:flashback/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The phone size the designs are drawn at.
const Size designSize = Size(390, 844);

/// Makes the test window a phone of [size] logical pixels.
void usePhone(WidgetTester tester, {Size size = designSize, double dpr = 1}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = size * dpr;
  addTearDown(tester.view.reset);
}

/// Pumps [home] inside the real app shell (theme, localisation, direction).
Future<void> pumpInApp(
  WidgetTester tester,
  Widget home, {
  String language = 'ar',
  Size size = designSize,
}) async {
  usePhone(tester, size: size);
  await tester.pumpWidget(FlashbackApp(locale: Locale(language), home: home));
  await tester.pump();
}
