import 'package:material_ui/material_ui.dart';

import '../../theme/colors.dart';
import 'result_model.dart';
import 'summary_card.dart';

/// Lets the result screen of a wide page draw the pointer's, the keyboard's
/// and the selection's marks over the card, outside the part that becomes the
/// shared image. The tiles below it draw no marks of their own.
class CardMarks extends InheritedWidget {
  const CardMarks({
    super.key,
    required this.tiles,
    required this.selected,
    required this.selectable,
    required this.onHover,
    required this.onFocus,
    required super.child,
  });

  /// Where each tile is.
  final Map<TileId, GlobalKey> tiles;

  /// The tile whose details are shown beside the card.
  final TileId? selected;

  /// Whether a tile can be selected at all.
  final bool selectable;
  final void Function(TileId tile, bool on) onHover;
  final void Function(TileId tile, bool on) onFocus;

  static CardMarks? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardMarks>();

  @override
  bool updateShouldNotify(CardMarks oldWidget) =>
      selected != oldWidget.selected || selectable != oldWidget.selectable;
}

/// Draws the marks. Its own area is exactly that of the card.
class CardMarksPainter extends CustomPainter {
  CardMarksPainter({
    required this.card,
    required this.tiles,
    required this.selected,
    required this.hovered,
    required this.focused,
    required Animation<double> reveal,
  }) : super(repaint: Listenable.merge([reveal, hovered, focused]));

  /// The boundary around the card.
  final GlobalKey card;
  final Map<TileId, GlobalKey> tiles;
  final TileId? selected;
  final ValueNotifier<TileId?> hovered;
  final ValueNotifier<TileId?> focused;

  static final double _scale = cardCanvasSize.width / cardDesignSize.width;

  /// The tile's place on the card. Null while it is not laid out.
  RRect? _place(TileId? id) {
    final tile = tiles[id]?.currentContext?.findRenderObject();
    final boundary = card.currentContext?.findRenderObject();
    if (tile is! RenderBox || boundary == null || !tile.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      tile.getTransformTo(boundary),
      Offset.zero & tile.size,
    );
    return RRect.fromRectAndRadius(
      rect,
      Radius.circular(tileRadius(id!) * _scale),
    );
  }

  void _ring(Canvas canvas, RRect? tile, double out, double width, Color c) {
    if (tile == null) return;
    canvas.drawRRect(
      tile.inflate(out),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = c,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The edge of the card: it has the same colour as the page.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.5),
        Radius.circular(cardCornerRadius),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = FbColors.outline,
    );
    if (hovered.value != selected) {
      final over = _place(hovered.value);
      if (over != null) {
        canvas.drawRRect(over, Paint()..color = const Color(0x1FFFFFFF));
        _ring(canvas, over, 2, 1.5, const Color(0x99F6F3FF));
      }
    }
    _ring(canvas, _place(selected), 2.5, 3, FbColors.white);
    _ring(canvas, _place(focused.value), 5, 1.5, FbColors.violetPale);
  }

  @override
  bool shouldRepaint(CardMarksPainter oldDelegate) =>
      selected != oldDelegate.selected;
}
