import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'typography.dart';

/// The single (dark) theme of the app.
ThemeData buildFlashbackTheme() {
  const scheme = ColorScheme.dark(
    primary: FbColors.lime,
    onPrimary: FbColors.background,
    secondary: FbColors.pink,
    onSecondary: FbColors.onPink,
    tertiary: FbColors.violetLight,
    surface: FbColors.background,
    onSurface: FbColors.text,
    outline: FbColors.outline,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: FbColors.background,
    fontFamily: fbFontFamily,
    splashFactory: InkRipple.splashFactory,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: fbFontFamily,
      bodyColor: FbColors.text,
      displayColor: FbColors.text,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: FbColors.lime,
      selectionColor: Color(0x668B6CFF),
      selectionHandleColor: FbColors.lime,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: FbColors.surface,
      contentTextStyle: rubik(15, weight: FbWeight.medium),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: FbColors.surface,
      surfaceTintColor: Color(0x00000000),
    ),
  );
}
