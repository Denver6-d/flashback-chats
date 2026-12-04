import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/colors.dart';

/// The app never gets wider than this, in logical pixels.
const double maxAppWidth = 480;

/// Keeps the whole app in a column of phone width, centred on wider windows.
/// On a window up to [maxWidth] wide it changes nothing. The website's wider
/// layouts (see AppLayout) use the whole window: their [maxWidth] is infinite.
///
/// It stands above the navigator, so screens, sheets and dialogs are all
/// inside the column, and what they learn about the screen's size is the
/// size of the column.
class PhoneColumn extends StatelessWidget {
  const PhoneColumn({
    super.key,
    required this.child,
    this.maxWidth = maxAppWidth,
  });

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = math.min(media.size.width, maxWidth);
    // What is left beside the column; a notch there is out of the way.
    final beside = (media.size.width - width) / 2;
    EdgeInsets inside(EdgeInsets e) => e.copyWith(
      left: math.max(0, e.left - beside),
      right: math.max(0, e.right - beside),
    );
    // The same widgets at every width, so that resizing a window across the
    // limit keeps the state of everything inside.
    return ColoredBox(
      color: FbColors.backdrop,
      child: Center(
        child: SizedBox(
          width: width,
          child: ClipRect(
            // Screens slide in from the side, over the edge of the column.
            clipBehavior: beside > 0 ? Clip.hardEdge : Clip.none,
            child: MediaQuery(
              data: media.copyWith(
                size: Size(width, media.size.height),
                padding: inside(media.padding),
                viewPadding: inside(media.viewPadding),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
