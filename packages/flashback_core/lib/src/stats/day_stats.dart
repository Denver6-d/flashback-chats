// Stats computed from "messages per day" inside a window
// (docs/plan.md, section 8). Index 0 is the window's first day.
import 'dart:typed_data';

/// A run of consecutive days, as offsets from the window start.
class DayRange {
  const DayRange(this.start, this.end);
  final int start;
  final int end;
  int get days => end - start + 1;
}

/// Longest run of consecutive days with at least one message. Ties go to the
/// most recent run. Null when no day has a message.
DayRange? longestStreak(Int32List perDay) {
  DayRange? best;
  var runStart = -1;
  for (var d = 0; d <= perDay.length; d++) {
    final active = d < perDay.length && perDay[d] > 0;
    if (active) {
      if (runStart < 0) runStart = d;
    } else if (runStart >= 0) {
      final run = DayRange(runStart, d - 1);
      if (best == null || run.days >= best.days) best = run;
      runStart = -1;
    }
  }
  return best;
}

/// Runs of days with no message at all, oldest first.
List<DayRange> silentRanges(Int32List perDay) {
  final out = <DayRange>[];
  var runStart = -1;
  for (var d = 0; d <= perDay.length; d++) {
    final silent = d < perDay.length && perDay[d] == 0;
    if (silent) {
      if (runStart < 0) runStart = d;
    } else if (runStart >= 0) {
      out.add(DayRange(runStart, d - 1));
      runStart = -1;
    }
  }
  return out;
}

/// Offset of the day with the most messages. Ties go to the most recent day.
/// -1 when no day has a message.
int mostActiveDay(Int32List perDay) {
  var best = -1, bestCount = 0;
  for (var d = 0; d < perDay.length; d++) {
    if (perDay[d] > 0 && perDay[d] >= bestCount) {
      best = d;
      bestCount = perDay[d];
    }
  }
  return best;
}
