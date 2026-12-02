import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the bundled Rubik font before every test file, so widget and golden
/// tests lay text out exactly as the app does.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = File('assets/fonts/Rubik-wght.ttf').readAsBytesSync();
  final loader = FontLoader('Rubik')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
  await testMain();
}
