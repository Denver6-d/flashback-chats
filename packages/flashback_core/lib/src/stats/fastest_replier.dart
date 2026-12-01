// "Fastest replier" (docs/plan.md, section 8).
//
// A reply is the first message from one person after a run of messages from
// the other; its time is measured from the LAST message of that run. Gaps of
// six hours or more are new conversations, not replies. Each person's score
// is the MEDIAN reply time.
//
// Precision: WhatsApp Android timestamps have minute precision, so a reply in
// the same minute measures 0 seconds and many medians are 0. Zero is a real
// value and is kept. iPhone WhatsApp has seconds; Instagram milliseconds.

/// Minimum replies per person for the stat to be shown.
const int minRepliesForFastest = 10;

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

/// True when two medians are too close to name a winner: they differ by less
/// than one minute, or by less than 10 % of the slower one.
bool isReplyTie(double a, double b) {
  final diff = (a - b).abs();
  final slower = a > b ? a : b;
  // "diff * 10 < slower" is "diff < 10 % of slower" without rounding error.
  return diff < 60 || diff * 10 < slower;
}

/// "Usually within X": whole minutes rounded up (at least 1) under an hour,
/// otherwise whole hours rounded to nearest.
class WithinTime {
  const WithinTime(this.value, this.unit);

  factory WithinTime.ofSeconds(double seconds) {
    if (seconds < 3600) {
      final minutes = (seconds / 60).ceil();
      return WithinTime(minutes < 1 ? 1 : minutes, 'minute');
    }
    return WithinTime((seconds / 3600).round(), 'hour');
  }

  final int value;

  /// "minute" or "hour".
  final String unit;
}
