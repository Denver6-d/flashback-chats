import '../model/period.dart';

const double msPerDayD = 86400000.0;

/// Calendar day of a local wall-clock time, as days since 1970-01-01.
int dayIndexOf(double tMs) => (tMs / msPerDayD).floor();

/// ISO date (`YYYY-MM-DD`) of a day index.
String isoDate(int dayIndex) {
  final d = DateTime.fromMillisecondsSinceEpoch(dayIndex * 86400000, isUtc: true);
  String two(int v) => v < 10 ? '0$v' : '$v';
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}

/// An inclusive range of calendar days.
class PeriodWindow {
  PeriodWindow(this.requested, this.effective, this.startDay, this.endDay);

  final Period requested;

  /// [Period.wholeChat] when the chat is not longer than the requested
  /// window; the card then shows «كل المحادثة».
  final Period effective;
  final int startDay;
  final int endDay;

  int get days => endDay - startDay + 1;
  bool contains(int day) => day >= startDay && day <= endDay;

  /// The window for [period] in a chat whose countable messages span
  /// [firstDay]..[lastDay]. The window always ends on [lastDay] (the anchor)
  /// and never starts before [firstDay].
  factory PeriodWindow.of(Period period, int firstDay, int lastDay) {
    final n = period.days;
    if (n == null) {
      return PeriodWindow(period, Period.wholeChat, firstDay, lastDay);
    }
    final start = lastDay - (n - 1);
    if (start <= firstDay) {
      return PeriodWindow(period, Period.wholeChat, firstDay, lastDay);
    }
    return PeriodWindow(period, period, start, lastDay);
  }
}
