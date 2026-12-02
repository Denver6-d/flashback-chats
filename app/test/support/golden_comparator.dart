import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Result of comparing two images block by block.
class BlockDiff {
  const BlockDiff({
    required this.sameSize,
    required this.blocks,
    required this.differing,
  });

  final bool sameSize;
  final int blocks;
  final int differing;

  double get fraction => blocks == 0 ? 1 : differing / blocks;
}

/// Side of a comparison block, in pixels.
const int goldenBlockSize = 8;

/// A block differs when the average of any colour channel over the block
/// moves by more than this (out of 255).
const int goldenBlockTolerance = 24;

/// At most this share of the blocks may differ.
const double goldenMaxDifferingBlocks = 0.02;

/// Compares two RGBA images by the average colour of [goldenBlockSize]
/// squares. Anti-aliasing differences at glyph edges average out; a missing,
/// moved or recoloured element does not.
BlockDiff compareBlocks(
  Uint8List a,
  Uint8List b, {
  required int width,
  required int height,
}) {
  if (a.length != b.length || a.length != width * height * 4) {
    return const BlockDiff(sameSize: false, blocks: 0, differing: 0);
  }
  var blocks = 0;
  var differing = 0;
  for (var by = 0; by < height; by += goldenBlockSize) {
    for (var bx = 0; bx < width; bx += goldenBlockSize) {
      final x1 = bx + goldenBlockSize < width ? bx + goldenBlockSize : width;
      final y1 = by + goldenBlockSize < height ? by + goldenBlockSize : height;
      final sum = [0, 0, 0, 0];
      for (var y = by; y < y1; y++) {
        var i = (y * width + bx) * 4;
        for (var x = bx; x < x1; x++) {
          for (var c = 0; c < 4; c++) {
            sum[c] += a[i + c] - b[i + c];
          }
          i += 4;
        }
      }
      final n = (x1 - bx) * (y1 - by);
      blocks++;
      if (sum.any((s) => s.abs() > goldenBlockTolerance * n)) differing++;
    }
  }
  return BlockDiff(sameSize: true, blocks: blocks, differing: differing);
}

Future<(Uint8List, int, int)> _decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final result = (data!.buffer.asUint8List(), image.width, image.height);
  image.dispose();
  codec.dispose();
  return result;
}

/// Golden images are made on Windows. Text is rasterised by a different
/// library on every operating system, so the same layout differs in the
/// anti-aliased edge pixels of every glyph.
///
/// - With [exact] (Windows) the comparison is pixel-exact, as usual.
/// - Elsewhere (the Linux CI) the images must have the same size and agree
///   block by block: see [compareBlocks].
class PlatformAwareGoldenComparator extends LocalFileComparator {
  PlatformAwareGoldenComparator(super.testFile, {required this.exact});

  final bool exact;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    if (exact) return super.compare(imageBytes, golden);
    final expected = Uint8List.fromList(await getGoldenBytes(golden));
    final (a, aw, ah) = await _decode(imageBytes);
    final (b, bw, bh) = await _decode(expected);
    if (aw != bw || ah != bh) {
      throw FlutterError(
        'Golden "$golden": size ${aw}x$ah, expected ${bw}x$bh.',
      );
    }
    final diff = compareBlocks(a, b, width: aw, height: ah);
    if (diff.fraction > goldenMaxDifferingBlocks) {
      throw FlutterError(
        'Golden "$golden": ${diff.differing} of ${diff.blocks} blocks differ '
        '(${(diff.fraction * 100).toStringAsFixed(2)}%, allowed '
        '${(goldenMaxDifferingBlocks * 100).toStringAsFixed(2)}%).',
      );
    }
    return true;
  }
}
