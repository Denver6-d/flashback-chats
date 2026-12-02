import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'fb_icon.dart';

/// A full-screen page: dark background, the designs' padding, and a column
/// that scrolls only when the screen is too short. A [Spacer] among
/// [children] pushes what follows to the bottom, like `margin-top: auto`.
class FbPage extends StatelessWidget {
  const FbPage({
    super.key,
    required this.children,
    this.top = 48,
    this.bottom = 28,
    this.gap = 0,
    this.background = FbColors.background,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  final List<Widget> children;

  /// Distance from the top edge of the screen, as drawn in the designs.
  final double top;
  final double bottom;

  /// Vertical gap between children (not added around a [Spacer]).
  final double gap;
  final Color background;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      if (i > 0 && gap > 0 && child is! Spacer && children[i - 1] is! Spacer) {
        items.add(SizedBox(height: gap));
      }
      items.add(child);
    }
    return Scaffold(
      backgroundColor: background,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  24,
                  math.max(top, safe.top + 12),
                  24,
                  math.max(bottom, safe.bottom + 12),
                ),
                child: Column(
                  crossAxisAlignment: crossAxisAlignment,
                  children: items,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «فلاش باك.» with the pink dot.
class FbWordmark extends StatelessWidget {
  const FbWordmark({super.key, required this.size, this.letterSpacing});

  final double size;
  final double? letterSpacing;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final style = rubik(
      size,
      weight: FbWeight.black,
      height: 1,
      letterSpacing: letterSpacing,
    );
    return Text.rich(
      TextSpan(
        text: l.wordmark,
        children: const [
          TextSpan(text: '.', style: TextStyle(color: FbColors.pink)),
        ],
      ),
      style: style,
      maxLines: 1,
      softWrap: false,
    );
  }
}

/// The square back button at the top of a guide screen.
class FbBackButton extends StatelessWidget {
  const FbBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        button: true,
        label: l.back,
        child: FbPressable(
          color: FbColors.surface,
          radius: 14,
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: FbIcon(
                FbIcons.chevron,
                size: 22,
                color: FbColors.text,
                flip: ltr,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A coloured, rounded, tappable surface with an ink ripple.
class FbPressable extends StatelessWidget {
  const FbPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.color = const Color(0x00000000),
    this.radius = 20,
    this.border,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double radius;
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border ?? BorderSide.none,
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: child,
      ),
    );
  }
}

/// A full-width button. Filled by default; with [outlineColor] it is
/// transparent with a border.
class FbButton extends StatelessWidget {
  const FbButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = FbColors.lime,
    this.foreground = FbColors.background,
    this.outlineColor,
    this.height = 58,
    this.radius = 20,
    this.fontSize = 18,
    this.weight = FbWeight.black,
    this.leading,
    this.trailing,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color foreground;
  final Color? outlineColor;
  final double height;
  final double radius;
  final double fontSize;
  final FontWeight weight;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final outline = outlineColor;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: FbPressable(
        color: outline == null ? color : const Color(0x00000000),
        radius: radius,
        border: outline == null ? null : BorderSide(color: outline, width: 2),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 10)],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: rubik(fontSize, weight: weight, color: foreground),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
