// "Fastest replier": the share of replies within an hour (docs/plan.md,
// section 8; owner decision of 3 Dec 2026).
//
// A handover is the first message from one person after a run of messages
// from the other. Its wait runs from the LAST message of that run. Every wait
// up to 14 days is a reply, overnight and multi-day ones included: leaving
// them out hid long delays. A longer wait is not a reply.
//
// Each person's score is the share of their replies that came within an hour.

/// Minimum replies per person for the stat to be shown.
const int minRepliesForFastest = 10;

/// A wait longer than this is not a reply; the message then starts a new
/// conversation.
const double maxReplyWaitMs = 14 * 24 * 60 * 60 * 1000.0;

/// A reply after at most this long counts as "within an hour".
const double replyWithinMs = 60 * 60 * 1000.0;

/// Median of [seconds] (the list is sorted in place). The mean of the two
/// middle values for an even count. NaN for an empty list.
double medianSeconds(List<double> seconds) {
  if (seconds.isEmpty) return double.nan;
  seconds.sort();
  final mid = seconds.length ~/ 2;
  return seconds.length.isOdd
      ? seconds[mid]
      : (seconds[mid - 1] + seconds[mid]) / 2;
}

/// [part] of [total] as a whole percentage. Rounded to nearest, but 100 means
/// every single one and 0 means none: 996 of 1,000 reads 99, not 100, next to
/// a wait of several days.
int sharePercent(int part, int total) {
  if (total <= 0 || part <= 0) return 0;
  if (part >= total) return 100;
  final rounded = (part * 100 / total).round();
  return rounded < 1 ? 1 : (rounded > 99 ? 99 : rounded);
}

/// True when the two shares differ by less than 2 percentage points. Computed
/// on whole numbers, so exactly 2 points is never a tie by rounding error.
bool isReplyTie({
  required int withinA,
  required int repliesA,
  required int withinB,
  required int repliesB,
}) {
  final diff = (withinA * repliesB - withinB * repliesA).abs();
  // |a/n - b/m| * 100 < 2, multiplied out.
  return diff * 50 < repliesA * repliesB;
}

/// A length of time as shown to the user: one number and one unit. Under one
/// minute it is [underMinute] («أقل من دقيقة» / "under a minute"), never
/// "1 minute".
class WithinTime {
  const WithinTime(this.value, this.unit);

  /// A usual reply time: whole minutes rounded up, then whole hours rounded
  /// to nearest.
  factory WithinTime.ofSeconds(double seconds) {
    if (seconds < 60) return const WithinTime(0, underMinute);
    if (seconds < 3600) return WithinTime((seconds / 60).ceil(), 'minute');
    return WithinTime((seconds / 3600).round(), 'hour');
  }

  /// A long wait: minutes, then hours up to two days, then days, each rounded
  /// to nearest.
  factory WithinTime.ofWait(double seconds) {
    if (seconds < 60) return const WithinTime(0, underMinute);
    final minutes = (seconds / 60).round();
    if (minutes < 60) return WithinTime(minutes, 'minute');
    final hours = (seconds / 3600).round();
    if (hours < 48) return WithinTime(hours, 'hour');
    return WithinTime((seconds / 86400).round(), 'day');
  }

  /// The unit of a time under one minute; its [value] is 0.
  static const String underMinute = 'underMinute';

  final int value;

  /// "underMinute", "minute", "hour" or "day".
  final String unit;

  @override
  bool operator ==(Object other) =>
      other is WithinTime && other.value == value && other.unit == unit;

  @override
  int get hashCode => Object.hash(value, unit);

  @override
  String toString() => 'WithinTime($value $unit)';
}
