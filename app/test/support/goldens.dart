import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Golden images have ONE source of truth: Linux, the CI runner
/// (`ubuntu-24.04`, Flutter pinned in `.github/workflows/ci.yml`).
///
/// Every operating system rasterises glyph edges slightly differently, so a
/// golden made on one system never matches another pixel for pixel. Rather
/// than loosen the comparison, golden tests are compared exactly, and only
/// on Linux. On other systems they are skipped; the layout checks that do not
/// need an image still run everywhere.
///
/// To update the images, push the change to the `update-goldens` branch:
/// `.github/workflows/goldens.yml` regenerates them on the CI runner and
/// uploads them as an artifact to commit. Never update them on Windows or
/// macOS.
final bool goldensEnabled = Platform.isLinux;

/// For `testWidgets(skip: ...)` on a golden test.
final bool skipGoldens = !goldensEnabled;

/// Compares [png] bytes with a golden file, exactly. Golden files are read
/// with real I/O, which needs to leave the test's fake clock.
Future<void> expectPngGolden(
  WidgetTester tester,
  Uint8List png,
  String path,
) async {
  await tester.runAsync(() => expectLater(png, matchesGoldenFile(path)));
}
