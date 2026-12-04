import 'dart:math' as math;

import 'package:flashback_core/flashback_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../phrases/arabic_numbers.dart' show westernDigits;
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/user_text.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import 'card_marks.dart';
import 'result_model.dart';
import 'reveal.dart';

/// The size the card is drawn at in the designs (docs/design, 07 to 09).
const Size cardDesignSize = Size(333, 592);

/// The fixed logical size of the card: 9:16. Captured at pixel ratio 3 it
/// gives the 1080x1920 story image.
const Size cardCanvasSize = Size(360, 640);

/// The card's rounded corners on the screen (the image has none): the
/// design's 24 on a 333-wide card.
final double cardCornerRadius =
    24 * cardCanvasSize.width / cardDesignSize.width;

/// The summary card: a fixed 360x640 canvas, laid out in the designs' own
/// units and scaled up evenly.
///
/// [t] is the reveal animation, 0 to 1; 1 is the final state.
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.data,
    this.t = 1,
    this.onTileTap,
  });

  final CardData data;
  final double t;
  final void Function(TileId tile)? onTileTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: cardCanvasSize,
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox.fromSize(
          size: cardDesignSize,
          // The card is an image: it ignores the system font scale and the
          // surrounding default text style, so it renders the same on the
          // result screen, in the exported PNG and in tests.
          child: MediaQuery.withNoTextScaling(
            child: DefaultTextStyle(
              style: rubik(14),
              child: _CardBody(data: data, t: t, onTileTap: onTileTap),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardBody extends StatelessWidget {
  const _CardBody({required this.data, required this.t, this.onTileTap});

  final CardData data;
  final double t;
  final void Function(TileId tile)? onTileTap;

  @override
  Widget build(BuildContext context) {
    final order = data.revealOrder;
    int indexOf(TileId id) => order.indexOf(id);
    VoidCallback? tap(TileId id) =>
        onTileTap == null ? null : () => onTileTap!(id);

    final tiles = data.tiles;
    final rows = [tiles.sublist(0, 3), tiles.sublist(3)];
    final fastest = data.fastest;

    return ColoredBox(
      color: FbColors.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(data: data),
            const SizedBox(height: 10),
            Expanded(
              flex: 76,
              child: _Revealed(
                index: indexOf(TileId.messages),
                t: t,
                child: _MessagesTile(
                  data: data,
                  progress: Reveal.count(indexOf(TileId.messages), t),
                  onTap: tap(TileId.messages),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              flex: 78,
              child: _Revealed(
                index: indexOf(TileId.media),
                t: t,
                child: _MediaTile(
                  data: data,
                  progress: Reveal.count(indexOf(TileId.media), t),
                  onTap: tap(TileId.media),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              flex: 164,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final row in rows) ...[
                    if (row != rows.first) const SizedBox(height: 8),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final tile in row) ...[
                            if (tile != row.first) const SizedBox(width: 8),
                            Expanded(
                              child: _Revealed(
                                index: indexOf(tile.id),
                                t: t,
                                child: _SmallTileView(
                                  tile: tile,
                                  progress: Reveal.count(indexOf(tile.id), t),
                                  onTap: tap(tile.id),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (fastest != null) ...[
              const SizedBox(height: 10),
              Expanded(
                flex: 52,
                child: _Revealed(
                  index: indexOf(TileId.fastest),
                  t: t,
                  child: _FastestStripView(
                    strip: fastest,
                    onTap: tap(TileId.fastest),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            _Footer(data: data),
          ],
        ),
      ),
    );
  }
}

/// A tile's entrance: it fades in and slides up into place.
class _Revealed extends StatelessWidget {
  const _Revealed({required this.index, required this.t, required this.child});

  final int index;
  final double t;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opacity = Reveal.opacity(index, t);
    if (opacity >= 1 && Reveal.offset(index, t) == 0) return child;
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(0, Reveal.offset(index, t)),
        child: child,
      ),
    );
  }
}

/// The corner radius of a tile, in the card's design units.
double tileRadius(TileId id) =>
    id == TileId.messages || id == TileId.media ? 18 : 16;

/// A coloured, rounded tile that opens its bottom sheet when tapped.
class _TileBox extends StatelessWidget {
  const _TileBox({
    required this.id,
    required this.color,
    required this.padding,
    required this.child,
    required this.onTap,
  });

  final TileId id;
  final Color color;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final marks = CardMarks.maybeOf(context);
    return Semantics(
      key: marks?.tiles[id],
      button: onTap != null,
      selected: marks != null && marks.selectable ? marks.selected == id : null,
      child: FbPressable(
        key: ValueKey('tile-${id.name}'),
        color: color,
        radius: tileRadius(id),
        drawsStates: marks == null,
        onHover: marks == null ? null : (on) => marks.onHover(id, on),
        onFocus: marks == null ? null : (on) => marks.onFocus(id, on),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A value that counts up from zero during the reveal.
class _ValueText extends StatelessWidget {
  const _ValueText({
    super.key,
    required this.value,
    required this.progress,
    required this.style,
  });

  final TileValue value;
  final double progress;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final count = value.count;
    final text = count == null || progress >= 1
        ? value.text
        : '${value.prefix}${westernDigits(Reveal.shown(count, progress))}'
              '${value.suffix}';
    return Text(
      text,
      maxLines: 1,
      softWrap: false,
      textDirection: value.isNumberOnly ? TextDirection.ltr : null,
      style: style,
    );
  }
}

/// One line of text that shrinks to fit its width, down to [minScale], and
/// is then cut with an ellipsis. Used for names, which can be long.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    this.minScale = 0.6,
    this.span,
  });

  final String text;
  final TextStyle style;
  final double minScale;

  /// Rich text to show instead of [text], made with a size that fits.
  final InlineSpan Function(TextStyle style)? span;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        var fitted = style;
        if (box.maxWidth.isFinite) {
          final painter = TextPainter(
            text: span?.call(style) ?? TextSpan(text: text, style: style),
            textDirection: direction,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          if (width > box.maxWidth && width > 0) {
            final scale = (box.maxWidth / width).clamp(minScale, 1.0);
            // A hair smaller than the exact fit, against rounding.
            fitted = style.copyWith(fontSize: style.fontSize! * scale * 0.99);
          }
        }
        final builder = span;
        return builder == null
            ? Text(
                text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: fitted,
              )
            : Text.rich(
                builder(fitted),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.data});

  final CardData data;

  @override
  Widget build(BuildContext context) {
    final instagram = data.source == ChatSource.instagram;
    final sample = data.sampleLabel;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    data.periodLabel,
                    style: rubik(11, color: FbColors.muted),
                  ),
                  const SizedBox(width: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: instagram ? FbColors.pink : FbColors.lime,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      child: Text(
                        data.sourceLabel,
                        style: rubik(
                          11,
                          weight: FbWeight.bold,
                          color: instagram
                              ? FbColors.onPink
                              : FbColors.background,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              _Names(data: data),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // A sample chat says so above the logo, on the screen and in the
        // image. A real chat's card has the logo alone, as it always had.
        if (sample == null)
          const FbWordmark(size: 17)
        else
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              DecoratedBox(
                key: const ValueKey('card-sample-badge'),
                decoration: BoxDecoration(
                  color: FbColors.violetPale,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  child: Text(
                    sample,
                    maxLines: 1,
                    softWrap: false,
                    style: rubik(
                      11,
                      weight: FbWeight.bold,
                      color: FbColors.background,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const FbWordmark(size: 17),
            ],
          ),
      ],
    );
  }
}

/// «علي و سارة». One line when it fits; long names get a line each.
class _Names extends StatelessWidget {
  const _Names({required this.data});

  final CardData data;

  static const double _oneLineMinScale = 0.7;

  /// A name in its own style when it needs one, else in the parent's.
  static TextSpan _name(String text, TextStyle style) {
    final own = userTextStyle(text, style);
    return TextSpan(text: text, style: identical(own, style) ? null : own);
  }

  @override
  Widget build(BuildContext context) {
    final style = rubik(24, weight: FbWeight.black, height: 1.15);
    final direction = Directionality.of(context);
    final plain = '${data.nameA} ${data.and} ${data.nameB}';

    InlineSpan both(TextStyle s) => TextSpan(
      style: s,
      children: [
        _name('\u{2068}${data.nameA}\u{2069} ', s),
        TextSpan(
          text: data.and,
          style: const TextStyle(color: FbColors.pink),
        ),
        _name(' \u{2068}${data.nameB}\u{2069}', s),
      ],
    );

    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: both(style),
          textDirection: direction,
          maxLines: 1,
        )..layout();
        final width = painter.width;
        painter.dispose();
        if (width * _oneLineMinScale <= box.maxWidth) {
          return FitText(
            plain,
            key: const ValueKey('card-names'),
            style: style,
            minScale: _oneLineMinScale,
            span: both,
          );
        }
        final small = rubik(19, weight: FbWeight.black, height: 1.15);
        return Column(
          key: const ValueKey('card-names'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FitText(
              '${data.nameA} ${data.and}',
              style: small,
              span: (s) => TextSpan(
                style: s,
                children: [
                  _name('\u{2068}${data.nameA}\u{2069} ', s),
                  TextSpan(
                    text: data.and,
                    style: const TextStyle(color: FbColors.pink),
                  ),
                ],
              ),
            ),
            FitText(data.nameB, style: userTextStyle(data.nameB, small)),
          ],
        );
      },
    );
  }
}

class _MessagesTile extends StatelessWidget {
  const _MessagesTile({
    required this.data,
    required this.progress,
    required this.onTap,
  });

  final CardData data;
  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final total = TileValue.count(data.total, text: westernDigits(data.total));
    return _TileBox(
      id: TileId.messages,
      color: FbColors.violet,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: _ValueText(
                    key: const ValueKey('card-total'),
                    value: total,
                    progress: progress,
                    style: rubik(
                      38,
                      weight: FbWeight.black,
                      color: FbColors.lime,
                      height: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                data.totalUnit,
                style: rubik(15, weight: FbWeight.bold, color: FbColors.white),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _SplitBar(shareA: data.shareA, grow: progress),
        ],
      ),
    );
  }
}

/// The two people's shares of the messages; it grows during the reveal.
class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.shareA, required this.grow});

  final double shareA;
  final double grow;

  @override
  Widget build(BuildContext context) {
    final a = (shareA * 1000).round().clamp(0, 1000);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: ColoredBox(
          color: FbColors.background,
          child: FractionallySizedBox(
            key: const ValueKey('card-split'),
            alignment: AlignmentDirectional.centerStart,
            widthFactor: grow.clamp(0.0, 1.0).toDouble(),
            child: Row(
              children: [
                if (a > 0)
                  Expanded(
                    flex: a,
                    child: const ColoredBox(
                      color: FbColors.personA,
                      child: SizedBox.expand(),
                    ),
                  ),
                if (a < 1000)
                  Expanded(
                    flex: 1000 - a,
                    child: const ColoredBox(
                      color: FbColors.personB,
                      child: SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({
    required this.data,
    required this.progress,
    required this.onTap,
  });

  final CardData data;
  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _TileBox(
      id: TileId.media,
      color: FbColors.pink,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitText(
                  data.mediaLabel,
                  minScale: 0.8,
                  style: rubik(
                    12,
                    weight: FbWeight.medium,
                    color: FbColors.onPink,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: _ValueText(
                    key: const ValueKey('card-media'),
                    value: TileValue.count(
                      data.media,
                      text: westernDigits(data.media),
                    ),
                    progress: progress,
                    style: rubik(
                      34,
                      weight: FbWeight.black,
                      color: FbColors.onPink,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FbIcon(
            data.variant == CardVariant.instagram
                ? FbIcons.reel
                : FbIcons.picture,
            size: 40,
            color: FbColors.onPink,
          ),
        ],
      ),
    );
  }
}

class _SmallTileView extends StatelessWidget {
  const _SmallTileView({
    required this.tile,
    required this.progress,
    required this.onTap,
  });

  final SmallTile tile;
  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final lime = tile.look == TileLook.lime;
    final valueStyle = rubik(
      tile.valueSize,
      weight: FbWeight.black,
      color: tile.valueColor,
    );
    return _TileBox(
      id: tile.id,
      color: switch (tile.look) {
        TileLook.lime => FbColors.lime,
        TileLook.surface => FbColors.surface,
      },
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FitText(
            tile.label,
            minScale: 0.8,
            style: userTextStyle(
              tile.label,
              lime
                  ? rubik(
                      11,
                      weight: FbWeight.medium,
                      color: FbColors.background,
                    )
                  : rubik(11, color: FbColors.muted),
            ),
          ),
          if (tile.value.countsUp)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: _ValueText(
                key: ValueKey('value-${tile.id.name}'),
                value: tile.value,
                progress: progress,
                style: valueStyle,
              ),
            )
          else
            FitText(
              tile.value.text,
              key: ValueKey('value-${tile.id.name}'),
              style: userTextStyle(tile.value.text, valueStyle),
            ),
        ],
      ),
    );
  }
}

class _FastestStripView extends StatelessWidget {
  const _FastestStripView({required this.strip, required this.onTap});

  final FastestStrip strip;
  final VoidCallback? onTap;

  /// Room the winner's name always keeps, before it starts to shrink.
  static const double _nameRoom = 48;

  @override
  Widget build(BuildContext context) {
    final labelStyle = rubik(11, color: FbColors.muted);
    final direction = Directionality.of(context);
    return _TileBox(
      id: TileId.fastest,
      color: FbColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final painter = TextPainter(
            text: TextSpan(text: strip.label, style: labelStyle),
            textDirection: direction,
            maxLines: 1,
          )..layout();
          final label = painter.width;
          painter.dispose();
          // Icon, label and the three gaps are fixed. The share takes what is
          // left after the name's room, scaled down if it has to be.
          final fixed = 20 + 8 + label + 8 + 8;
          final shareRoom = math.max(40.0, box.maxWidth - fixed - _nameRoom);
          return Row(
            children: [
              const FbIcon(FbIcons.bolt, size: 20, color: FbColors.lime),
              const SizedBox(width: 8),
              Text(
                strip.label,
                maxLines: 1,
                softWrap: false,
                style: labelStyle,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FitText(
                  strip.name,
                  key: const ValueKey('card-fastest-name'),
                  style: userTextStyle(
                    strip.name,
                    rubik(18, weight: FbWeight.black, color: strip.nameColor),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: shareRoom),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    strip.share,
                    key: const ValueKey('card-fastest-share'),
                    maxLines: 1,
                    softWrap: false,
                    style: rubik(
                      13,
                      weight: FbWeight.bold,
                      color: FbColors.textSoft,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.data});

  final CardData data;

  @override
  Widget build(BuildContext context) {
    final style = rubik(10, color: FbColors.muted);
    return Row(
      children: [
        Text(data.footer, style: style),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            data.dateRange,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}
