import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file: loads the bundled Rubik font, so widget and
/// golden tests lay text out exactly as the app does.
///
/// Golden images use Flutter's standard, pixel-exact comparison, on Linux
/// only (see support/goldens.dart).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = File('assets/fonts/Rubik-wght.ttf').readAsBytesSync();
  final loader = FontLoader('Rubik')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
  await testMain();
}
