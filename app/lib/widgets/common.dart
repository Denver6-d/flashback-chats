import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';
import 'app_layout.dart';
import 'fb_icon.dart';

/// A full-screen page: dark background, the designs' padding, and a column
/// that scrolls only when the screen is too short. A [Spacer] among
/// [children] pushes what follows to the bottom, like `margin-top: auto`.
///
/// On a desktop page the column is at most [desktopWidth] wide and stands in
/// the middle of the page, with a small gap in place of a [Spacer].
class FbPage extends StatelessWidget {
  const FbPage({
    super.key,
    required this.children,
    this.top = 48,
    this.bottom = 28,
    this.gap = 0,
    this.background = FbColors.background,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.desktopWidth = 560,
  });

  final List<Widget> children;
  final double desktopWidth;

  /// Distance from the top edge of the screen, as drawn in the designs.
  final double top;
  final double bottom;

  /// Vertical gap between children. A [Spacer] adds to it.
  final double gap;
  final Color background;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final layout = AppLayout.of(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      // A Spacer is a flexible gap that never shrinks below [gap].
      if (i > 0 && gap > 0 && children[i - 1] is! Spacer) {
        items.add(SizedBox(height: gap));
      }
      items.add(
        layout.isDesktop && child is Spacer
            ? const SizedBox(height: 12)
            : child,
      );
    }
    return Scaffold(
      backgroundColor: background,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  layout.sideMargin(box.maxWidth, desktopWidth: desktopWidth),
                  math.max(layout.isDesktop ? 32 : top, safe.top + 12),
                  layout.sideMargin(box.maxWidth, desktopWidth: desktopWidth),
                  math.max(layout.isDesktop ? 32 : bottom, safe.bottom + 12),
                ),
                child: Column(
                  mainAxisAlignment: layout.isDesktop
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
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
          TextSpan(
            text: '.',
            style: TextStyle(color: FbColors.pink),
          ),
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
///
/// On the website's wide layouts it also shows clearly when the pointer is
/// over it, and has a ring when the keyboard is on it.
class FbPressable extends StatefulWidget {
  const FbPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.color = const Color(0x00000000),
    this.radius = 20,
    this.border,
    this.drawsStates = true,
    this.onHover,
    this.onFocus,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double radius;
  final BorderSide? border;

  /// False when somebody else draws the pointer's and the keyboard's marks,
  /// told by [onHover] and [onFocus]: then nothing here ever changes.
  final bool drawsStates;
  final ValueChanged<bool>? onHover;
  final ValueChanged<bool>? onFocus;

  @override
  State<FbPressable> createState() => _FbPressableState();
}

class _FbPressableState extends State<FbPressable> {
  bool _focused = false;

  WidgetStateProperty<Color?>? _overlay({required bool wide}) {
    if (!widget.drawsStates) {
      return const WidgetStatePropertyAll(Color(0x00000000));
    }
    if (!wide) return null; // Material's own, as on a phone
    final light = widget.color.a > 0.5 && widget.color.computeLuminance() > 0.4;
    final tint = light ? FbColors.background : FbColors.white;
    return WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) return tint.withAlpha(0x38);
      if (states.contains(WidgetState.hovered)) return tint.withAlpha(0x24);
      return const Color(0x00000000);
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = AppLayout.of(context).isWide;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(widget.radius),
      side: widget.border ?? BorderSide.none,
    );
    return CustomPaint(
      foregroundPainter: wide && widget.drawsStates && _focused
          ? FocusRingPainter(widget.radius)
          : null,
      child: Material(
        color: widget.color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          customBorder: shape,
          mouseCursor: wide ? WidgetStateMouseCursor.clickable : null,
          overlayColor: _overlay(wide: wide),
          splashFactory: widget.drawsStates ? null : NoSplash.splashFactory,
          onHover: widget.onHover,
          onFocusChange: (focused) {
            if (focused != _focused) setState(() => _focused = focused);
            widget.onFocus?.call(focused);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// The ring around what the keyboard is on.
class FocusRingPainter extends CustomPainter {
  const FocusRingPainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(4),
        Radius.circular(radius + 4),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = FbColors.violetPale,
    );
  }

  @override
  bool shouldRepaint(FocusRingPainter oldDelegate) =>
      radius != oldDelegate.radius;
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
                if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
