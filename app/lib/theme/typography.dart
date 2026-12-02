import 'package:flutter/painting.dart';

import '../platform/fallback_fonts.dart';
import 'colors.dart';

/// The bundled font family (assets/fonts, SIL Open Font License).
const String fbFontFamily = 'Rubik';

/// A Rubik text style. Rubik is one variable font file, so the weight is also
/// set on its `wght` axis. Nothing is fetched at runtime.
TextStyle rubik(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = FbColors.text,
  double? height,
  double? letterSpacing,
}) {
  return TextStyle(
    // Not inherited: Material's default text style would add its own letter
    // spacing and line height, which the designs do not have.
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fbFontFamily,
    // Website: emoji and symbols from the self-hosted fonts.
    fontFamilyFallback: textFallbackFamilies,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    decoration: TextDecoration.none,
  );
}

/// The four weights the designs use.
abstract final class FbWeight {
  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const bold = FontWeight.w700;
  static const black = FontWeight.w900;
}
