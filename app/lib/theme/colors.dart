import 'dart:ui';

/// The Flashback palette (docs/plan.md, section 2, and docs/design).
abstract final class FbColors {
  static const background = Color(0xFF0D0B1A);

  /// Behind the result card.
  static const backdrop = Color(0xFF05040C);
  static const text = Color(0xFFF6F3FF);
  static const textSoft = Color(0xFFD9D4F0);
  static const muted = Color(0xFFA49FBF);
  static const placeholder = Color(0xFF7D7899);
  static const surface = Color(0xFF1A1730);
  static const outline = Color(0xFF3A3560);
  static const lime = Color(0xFFC8F560);
  static const pink = Color(0xFFFF4F8B);

  /// Text on a pink surface.
  static const onPink = Color(0xFF1A0B14);
  static const violet = Color(0xFF6C4BFF);
  static const violetLight = Color(0xFF8B6CFF);
  static const violetPale = Color(0xFFB9A6FF);
  static const white = Color(0xFFFFFFFF);

  /// The first and the second person, wherever a split is shown.
  static const personA = lime;
  static const personB = pink;
}
