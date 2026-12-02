import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/golden_comparator.dart';

/// Runs before every test file.
///
/// 1. Loads the bundled Rubik font, so widget and golden tests lay text out
///    exactly as the app does.
/// 2. Installs the golden comparator: pixel-exact on Windows, where the
///    golden images are made, and structural elsewhere (see
///    `support/golden_comparator.dart`).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = File('assets/fonts/Rubik-wght.ttf').readAsBytesSync();
  final loader = FontLoader('Rubik')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();

  final base = goldenFileComparator;
  if (base is LocalFileComparator) {
    goldenFileComparator = PlatformAwareGoldenComparator(
      base.basedir.resolve('golden_test.dart'),
      exact: Platform.isWindows,
    );
  }
  await testMain();
}
