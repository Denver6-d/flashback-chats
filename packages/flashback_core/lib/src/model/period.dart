/// The period a result covers (docs/plan.md, section 8, Q4).
///
/// Rolling windows end on the day of the last message in the export, never on
/// today. The card label is «آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة»,
/// never a calendar year.
enum Period {
  lastWeek(7),
  lastMonth(30),
  lastYear(365),
  wholeChat(null);

  const Period(this.days);

  /// Window length in calendar days; null for the whole chat.
  final int? days;
}
