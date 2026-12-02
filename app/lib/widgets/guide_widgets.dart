import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';
import '../theme/typography.dart';
import 'common.dart';
import 'fb_icon.dart';

/// Guide texts may contain «⋮» (the menu button) and an arrow («←» or «→»).
/// Rubik has no glyph for them, so they are drawn as inline icons instead of
/// depending on whatever fallback font the device has.
InlineSpan guideSpan(String text, TextStyle style) {
  final parts = <InlineSpan>[];
  final buffer = StringBuffer();
  void flush() {
    if (buffer.isEmpty) return;
    parts.add(TextSpan(text: buffer.toString()));
    buffer.clear();
  }

  final size = (style.fontSize ?? 15) * 1.05;
  for (final rune in text.runes) {
    final FbIconData? icon;
    var flip = false;
    switch (rune) {
      case 0x22EE: // ⋮
        icon = FbIcons.kebab;
      case 0x2190: // ←
        icon = FbIcons.arrow;
      case 0x2192: // →
        icon = FbIcons.arrow;
        flip = true;
      default:
        icon = null;
    }
    if (icon == null) {
      buffer.writeCharCode(rune);
      continue;
    }
    flush();
    parts.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: FbIcon(
          icon,
          size: size,
          color: style.color ?? FbColors.text,
          flip: flip,
        ),
      ),
    );
  }
  flush();
  return TextSpan(style: style, children: parts);
}

/// One numbered step of an export guide. A [highlight]ed step has a lime
/// badge and border: it is the one users get wrong.
class GuideStep extends StatelessWidget {
  const GuideStep({
    super.key,
    required this.number,
    required this.text,
    this.note,
    this.highlight = false,
    this.compact = false,
  });

  final int number;
  final String text;
  final String? note;
  final bool highlight;

  /// The WhatsApp guide uses slightly smaller steps than the Instagram one.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final badge = compact ? 32.0 : 36.0;
    final accent = highlight ? FbColors.lime : FbColors.violetLight;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FbColors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 18),
        border: Border.all(
          color: highlight ? FbColors.lime : const Color(0x00000000),
          width: 2,
        ),
      ),
      child: Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 9)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(compact ? 10 : 12),
              ),
              child: SizedBox(
                width: badge,
                height: badge,
                child: Center(
                  child: Text(
                    '$number',
                    style: rubik(
                      compact ? 16 : 18,
                      weight: FbWeight.black,
                      color: FbColors.background,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: compact ? 12 : 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    guideSpan(
                      text,
                      rubik(
                        compact ? 15 : 16,
                        weight: highlight && !compact
                            ? FbWeight.bold
                            : FbWeight.medium,
                        height: compact ? 1.4 : null,
                      ),
                    ),
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      note!,
                      style: rubik(compact ? 12 : 13, color: FbColors.lime),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of equally wide options, exactly one selected.
class FbSegmented<T> extends StatelessWidget {
  const FbSegmented({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    required this.semanticLabel,
    this.selectedColor = FbColors.text,
    this.radius = 16,
    this.padding = 5,
    this.gap = 6,
  });

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;
  final String semanticLabel;
  final Color selectedColor;
  final double radius;
  final double padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FbColors.surface,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Row(
            children: [
              for (var i = 0; i < values.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(
                  child: _SegmentButton(
                    key: ValueKey('segment-${values[i]}'),
                    label: labels[i],
                    selected: values[i] == selected,
                    selectedColor: selectedColor,
                    radius: radius - 4,
                    onTap: () => onChanged(values[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.radius,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedColor;
  final double radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: FbPressable(
        color: selected ? selectedColor : const Color(0x00000000),
        radius: radius,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: rubik(
                  15,
                  weight: selected ? FbWeight.bold : FbWeight.medium,
                  color: selected ? FbColors.background : FbColors.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small icon followed by an explanatory line.
class FbNote extends StatelessWidget {
  const FbNote({
    super.key,
    required this.icon,
    required this.text,
    this.fontSize = 14,
    this.boxed = false,
  });

  final Widget icon;
  final String text;
  final double fontSize;

  /// Draw a thin outline around the note.
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: icon),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: rubik(fontSize, color: FbColors.textSoft, height: 1.6),
          ),
        ),
      ],
    );
    if (!boxed) return row;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FbColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: row,
      ),
    );
  }
}
