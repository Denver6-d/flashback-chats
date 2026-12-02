import 'package:flutter/animation.dart';

/// Timing of the first-open reveal (docs/plan.md, section 12): tiles appear
/// one after another, numbers count up from zero and the split bar grows.
/// Everything is driven by one controller running from 0 to 1.
abstract final class Reveal {
  /// The whole animation.
  static const Duration total = Duration(milliseconds: 2500);

  /// Delay between one tile and the next.
  static const Duration stagger = Duration(milliseconds: 220);

  /// A tile's own slide-up, with a slight bounce.
  static const Duration entrance = Duration(milliseconds: 420);

  /// Numbers count up for about this long, never past the end.
  static const Duration countUp = Duration(milliseconds: 1100);

  /// How far below its place a tile starts, in card units.
  static const double slide = 18;

  static const Curve _slideCurve = Curves.easeOutBack;
  static const Curve _countCurve = Curves.easeOutCubic;

  static double _span(double t, int startMs, int lengthMs) {
    final now = t * total.inMilliseconds;
    if (now <= startMs) return 0;
    if (now >= startMs + lengthMs) return 1;
    return (now - startMs) / lengthMs;
  }

  static int _start(int index) => index * stagger.inMilliseconds;

  /// Opacity of tile [index] at time [t] (0 to 1 of [total]).
  static double opacity(int index, double t) {
    final e = _span(t, _start(index), entrance.inMilliseconds);
    return (e / 0.6).clamp(0.0, 1.0).toDouble();
  }

  /// Vertical offset of tile [index] at [t]; negative while it overshoots.
  static double offset(int index, double t) {
    final e = _span(t, _start(index), entrance.inMilliseconds);
    if (e >= 1) return 0;
    return slide * (1 - _slideCurve.transform(e));
  }

  /// Progress of the count-up of tile [index] at [t], eased out, 0 to 1.
  /// It starts when the tile appears and ends after [countUp], or with the
  /// animation if that comes first.
  static double count(int index, double t) {
    final start = _start(index);
    final room = total.inMilliseconds - start;
    final length = room < countUp.inMilliseconds
        ? room
        : countUp.inMilliseconds;
    final e = _span(t, start, length);
    return e >= 1 ? 1 : _countCurve.transform(e);
  }

  /// The number shown while counting up to [target].
  static int shown(int target, double progress) =>
      progress >= 1 ? target : (target * progress).round();
}
