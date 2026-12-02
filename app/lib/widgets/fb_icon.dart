import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// One stroked icon from the designs, on a 24x24 grid: SVG path data plus
/// circles and rounded rectangles.
class FbIconData {
  const FbIconData({
    this.paths = const [],
    this.circles = const [],
    this.rects = const [],
    this.strokeWidth = 2,
  });

  final List<String> paths;

  /// Each circle is `[cx, cy, r]`.
  final List<List<double>> circles;

  /// Each rectangle is `[x, y, width, height, radius]`.
  final List<List<double>> rects;
  final double strokeWidth;
}

class _FlutterPathProxy extends PathProxy {
  _FlutterPathProxy(this.path);
  final Path path;

  @override
  void close() => path.close();

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

final Map<FbIconData, Path> _pathCache = {};

Path _buildPath(FbIconData data) {
  final path = Path();
  final proxy = _FlutterPathProxy(path);
  for (final d in data.paths) {
    writeSvgPathDataToPath(d, proxy);
  }
  for (final c in data.circles) {
    path.addOval(Rect.fromCircle(center: Offset(c[0], c[1]), radius: c[2]));
  }
  for (final r in data.rects) {
    path.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(r[0], r[1], r[2], r[3]),
        Radius.circular(r[4]),
      ),
    );
  }
  return path;
}

/// Draws an [FbIconData] as a decorative, stroked icon.
class FbIcon extends StatelessWidget {
  const FbIcon(
    this.data, {
    super.key,
    required this.size,
    required this.color,
    this.strokeWidth,
    this.flip = false,
  });

  final FbIconData data;
  final double size;
  final Color color;

  /// Overrides the icon's own stroke width (in 24-grid units).
  final double? strokeWidth;

  /// Draw the icon mirrored horizontally (for arrows that follow the text
  /// direction).
  final bool flip;

  @override
  Widget build(BuildContext context) {
    final mirror = flip;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _FbIconPainter(
            data,
            color,
            strokeWidth ?? data.strokeWidth,
            mirror,
          ),
        ),
      ),
    );
  }
}

class _FbIconPainter extends CustomPainter {
  _FbIconPainter(this.data, this.color, this.strokeWidth, this.mirror);

  final FbIconData data;
  final Color color;
  final double strokeWidth;
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _pathCache[data] ??= _buildPath(data);
    final scale = math.min(size.width, size.height) / 24;
    canvas.save();
    if (mirror) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.scale(scale);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FbIconPainter old) =>
      old.data != data ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.mirror != mirror;
}

/// The icons used by the screen designs (docs/design).
abstract final class FbIcons {
  static const instagram = FbIconData(
    rects: [
      [3, 3, 18, 18, 5],
    ],
    circles: [
      [12, 12, 4],
      [17.5, 6.5, 0.8],
    ],
  );
  static const whatsapp = FbIconData(
    paths: ['M21 12a8.5 8.5 0 0 1-12.6 7.4L3 21l1.6-5.2A8.5 8.5 0 1 1 21 12z'],
  );
  static const lock = FbIconData(
    rects: [
      [4, 11, 16, 10, 2],
    ],
    paths: ['M8 11V7a4 4 0 0 1 8 0v4'],
  );

  /// Points right. As a back arrow it is right in RTL and flipped in LTR.
  static const chevron = FbIconData(paths: ['M9 6l6 6-6 6']);
  static const external = FbIconData(
    paths: [
      'M14 4h6v6',
      'M20 4l-9 9',
      'M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5',
    ],
    strokeWidth: 2.2,
  );
  static const clock = FbIconData(
    circles: [
      [12, 12, 9],
    ],
    paths: ['M12 7v5l3 2'],
  );
  static const info = FbIconData(
    circles: [
      [12, 12, 9],
    ],
    paths: ['M12 8h.01', 'M11 12h1v5h1'],
  );
  static const upload = FbIconData(
    paths: ['M12 16V4', 'M7 9l5-5 5 5', 'M5 20h14'],
    strokeWidth: 2.4,
  );
  static const tap = FbIconData(
    paths: [
      'M9 11V5a2 2 0 0 1 4 0v6',
      'M13 9a2 2 0 0 1 4 0v3',
      'M17 11a2 2 0 0 1 4 0v4a7 7 0 0 1-7 7h-1a7 7 0 0 1-6-3.4L4 15a2 2 0 0 1 3.4-2L9 15',
    ],
  );
  static const picture = FbIconData(
    rects: [
      [3, 3, 18, 18, 5],
    ],
    circles: [
      [9, 9, 1.8],
    ],
    paths: ['M21 15l-5-5L5 21'],
    strokeWidth: 1.8,
  );
  static const reel = FbIconData(
    rects: [
      [3, 3, 18, 18, 5],
    ],
    paths: ['M10 9l5 3-5 3z'],
    strokeWidth: 1.8,
  );
  static const bolt = FbIconData(paths: ['M13 2L4 14h7l-1 8 9-12h-7z']);
  static const close = FbIconData(
    paths: ['M6 6l12 12M18 6L6 18'],
    strokeWidth: 2.2,
  );

  /// The "more" menu of WhatsApp on Android (three vertical dots).
  static const kebab = FbIconData(
    circles: [
      [12, 5, 0.9],
      [12, 12, 0.9],
      [12, 19, 0.9],
    ],
    strokeWidth: 2.2,
  );

  /// Points left; flipped for "next" in left-to-right text.
  static const arrow = FbIconData(paths: ['M19 12H5', 'M11 6l-6 6 6 6']);
  static const search = FbIconData(
    circles: [
      [11, 11, 7],
    ],
    paths: ['M20 20l-3.5-3.5'],
  );

  // Error screens (stroke 1.8).
  static const fileCode = FbIconData(
    paths: [
      'M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z',
      'M14 3v5h5',
      'M10 13l-2 2 2 2',
      'M14 13l2 2-2 2',
    ],
    strokeWidth: 1.8,
  );
  static const fileQuestion = FbIconData(
    paths: [
      'M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z',
      'M14 3v5h5',
      'M10 12.5a2 2 0 1 1 2.6 1.9c-.4.2-.6.5-.6.9v.4',
      'M12 18h.01',
    ],
    strokeWidth: 1.8,
  );
  static const group = FbIconData(
    circles: [
      [9, 8, 3.5],
      [17, 9, 2.8],
    ],
    paths: ['M2.5 20a6.5 6.5 0 0 1 13 0', 'M16 14.2a5.5 5.5 0 0 1 5.5 5.8'],
    strokeWidth: 1.8,
  );
  static const person = FbIconData(
    circles: [
      [12, 8, 4],
    ],
    paths: ['M4.5 21a7.5 7.5 0 0 1 15 0'],
    strokeWidth: 1.8,
  );
  static const calendar = FbIconData(
    rects: [
      [3.5, 5, 17, 15.5, 3],
    ],
    paths: ['M3.5 10h17', 'M8 3v4', 'M16 3v4'],
    strokeWidth: 1.8,
  );
  static const puzzle = FbIconData(
    paths: [
      'M9 4h3a2 2 0 1 1 4 0h3v5a2 2 0 1 1 0 4v6h-5a2 2 0 1 0-4 0H5v-6a2 2 0 1 0 0-4V4z',
    ],
    strokeWidth: 1.8,
  );
  static const globe = FbIconData(
    circles: [
      [12, 12, 9],
    ],
    paths: ['M3 12h18', 'M12 3a14 14 0 0 1 0 18', 'M12 3a14 14 0 0 0 0 18'],
    strokeWidth: 1.8,
  );
  static const warning = FbIconData(
    circles: [
      [12, 12, 9],
    ],
    paths: ['M12 7.5v5.5', 'M12 16.5h.01'],
    strokeWidth: 1.8,
  );
}
