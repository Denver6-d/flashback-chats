import 'package:flutter/foundation.dart';

import 'fallback_font_files.dart';

/// The family names of the website's self-hosted emoji and symbol fonts, one
/// per file, emoji first. tool/build_web.dart lists them under these names in
/// the built FontManifest.json, so the engine registers them in one batch as
/// the page starts, before any file is picked.
final List<String> fallbackFontFamilies = [
  for (var i = 0; i < fallbackFontFiles.length; i++) 'FlashbackFallback$i',
];

/// Fallback families for the app's text style: the self-hosted fonts on the
/// website; none on Android, where the system draws emoji.
List<String>? get textFallbackFamilies => kIsWeb ? fallbackFontFamilies : null;

/// The family of Noto Sans Arabic among [fallbackFontFamilies].
final String arabicFallbackFamily =
    fallbackFontFamilies[fallbackFontFiles.indexWhere(
      (path) => path.startsWith('notosansarabic/'),
    )];
