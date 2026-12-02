import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'summary_card.dart';

/// The card's 360x640 canvas at this pixel ratio is a 1080x1920 story image.
const double cardExportPixelRatio = 3;

/// Size of the exported image, in pixels.
final Size cardExportSize = cardCanvasSize * cardExportPixelRatio;

/// Renders the card's own [RepaintBoundary] to a 1080x1920 PNG.
///
/// Only what is inside that boundary is captured: the hint line above the
/// card and the share button below it are outside, so they can never be in
/// the shared image (docs/plan.md, section 10).
///
/// [cardKey] must be the key of the boundary, and the card must have been
/// painted in its final state.
Future<Uint8List> renderCardPng(GlobalKey cardKey) async {
  final boundary =
      cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: cardExportPixelRatio);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
