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

/// True when two medians are too close to name a winner (owner decisions,
/// 2 Dec 2026):
///
/// - the labels the user sees are the same («أقل من دقيقة» twice, "within
///   3 minutes" twice, ...);
/// - they differ by less than one minute, or by less than 10 % of the slower
///   one;
/// - on a file with minute precision (WhatsApp on Android), they differ by
///   one minute or less: a 0 against a 1 is within the rounding of the clock.
bool isReplyTie(double a, double b, {bool minutePrecision = false}) {
  if (WithinTime.ofSeconds(a) == WithinTime.ofSeconds(b)) return true;
  final diff = (a - b).abs();
  if (minutePrecision && diff <= 60) return true;
  final slower = a > b ? a : b;
  // "diff * 10 < slower" is "diff < 10 % of slower" without rounding error.
  return diff < 60 || diff * 10 < slower;
}

/// "Usually within X", as shown to the user:
///
/// - under one minute: [underMinute] («أقل من دقيقة» / "under a minute"),
///   never "1 minute";
/// - under an hour: whole minutes rounded up;
/// - otherwise whole hours rounded to nearest.
class WithinTime {
  const WithinTime(this.value, this.unit);

  factory WithinTime.ofSeconds(double seconds) {
    if (seconds < 60) return const WithinTime(0, underMinute);
    if (seconds < 3600) return WithinTime((seconds / 60).ceil(), 'minute');
    return WithinTime((seconds / 3600).round(), 'hour');
  }

  /// The unit of a median under one minute; its [value] is 0.
  static const String underMinute = 'underMinute';

  final int value;

  /// "underMinute", "minute" or "hour".
  final String unit;

  @override
  bool operator ==(Object other) =>
      other is WithinTime && other.value == value && other.unit == unit;

  @override
  int get hashCode => Object.hash(value, unit);

  @override
  String toString() => 'WithinTime($value $unit)';
}
