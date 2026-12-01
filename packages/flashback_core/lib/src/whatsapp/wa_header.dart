import '../model/chat_meta.dart';

/// The two header layouts WhatsApp writes (docs/whatsapp-formats.md, section 2).
enum WaStyle {
  /// `date, time - Name: text`
  android,

  /// `[date, time:ss] Name: text`
  iphone,
}

const int msPerDay = 86400000;

// Digits: ASCII, Arabic-Indic, Persian.
const _d = '[0-9\u{660}-\u{669}\u{6F0}-\u{6F9}]';
// Direction marks that WhatsApp sprinkles into headers.
const _m = '[\u{200E}\u{200F}\u{202A}-\u{202E}\u{2066}-\u{2069}\u{FEFF}]*';
// Space, NBSP, NNBSP.
const _sp = '[ \u{A0}\u{202F}]';
const _ampm = '([aApP]\\.?[mM]\\.?|[\u{635}\u{645}])';
const _date = '($_d{1,4})$_m[./-]$_m($_d{1,2})$_m[./-]$_m($_d{1,4})$_m';
const _time = '($_d{1,2})[:.]($_d{2})(?:[:.]($_d{2}))?(?:$_sp*$_m$_ampm)?';

final RegExp _android = RegExp('^$_m$_date[,\u{60C}]?$_sp+$_m$_time$_m$_sp-$_sp');
final RegExp _iphone =
    RegExp('^$_m\\[$_m$_date[,\u{60C}]?$_sp+$_m$_time$_m\\]$_sp');

/// Reusable header matcher. [match] fills the fields and returns true when the
/// line starts with a syntactically valid WhatsApp header of either style.
///
/// Only the header region is normalized (marks, special spaces, Arabic-Indic
/// digits, Arabic comma). The rest of the line is left untouched.
class WaHeader {
  WaStyle style = WaStyle.android;

  /// The three date components in file order.
  int c1 = 0, c2 = 0, c3 = 0;

  /// Number of digits in the first and third date component.
  int c1Digits = 0, c3Digits = 0;

  /// Seconds since midnight, after applying AM/PM.
  int secondOfDay = 0;
  bool hasSeconds = false;
  bool twelveHour = false;
  bool arabicDigits = false;

  /// Index in the line where the part after the header starts.
  int restStart = 0;

  bool match(String line) {
    if (line.length < 12) return false;
    final c0 = line.codeUnitAt(0);
    // Cheap rejection: a header starts with a digit, '[' or a direction mark.
    final plausible = (c0 >= 0x30 && c0 <= 0x39) ||
        c0 == 0x5B ||
        (c0 >= 0x0660 && c0 <= 0x0669) ||
        (c0 >= 0x06F0 && c0 <= 0x06F9) ||
        (c0 >= 0x200E && c0 <= 0x202E) ||
        (c0 >= 0x2066 && c0 <= 0x2069) ||
        c0 == 0xFEFF;
    if (!plausible) return false;

    var m = _android.matchAsPrefix(line);
    if (m != null) {
      style = WaStyle.android;
    } else {
      m = _iphone.matchAsPrefix(line);
      if (m == null) return false;
      style = WaStyle.iphone;
    }

    arabicDigits = false;
    final g1 = m.group(1)!, g3 = m.group(3)!;
    c1 = _num(g1);
    c2 = _num(m.group(2)!);
    c3 = _num(g3);
    c1Digits = g1.length;
    c3Digits = g3.length;

    var hour = _num(m.group(4)!);
    final minute = _num(m.group(5)!);
    final sec = m.group(6);
    hasSeconds = sec != null;
    final second = sec == null ? 0 : _num(sec);
    final ap = m.group(7);
    twelveHour = ap != null;
    if (ap != null) {
      final a = ap.codeUnitAt(0);
      final isPm = a == 0x70 || a == 0x50 || a == 0x0645; // p, P, م
      if (hour < 1 || hour > 12) return false;
      if (isPm) {
        if (hour != 12) hour += 12;
      } else if (hour == 12) {
        hour = 0;
      }
    }
    if (hour > 23 || minute > 59 || second > 59) return false;
    secondOfDay = (hour * 60 + minute) * 60 + second;
    restStart = m.end;
    return true;
  }

  int _num(String s) {
    var v = 0;
    for (var i = 0; i < s.length; i++) {
      var c = s.codeUnitAt(i);
      if (c >= 0x0660) {
        arabicDigits = true;
        c = c >= 0x06F0 ? c - 0x06F0 : c - 0x0660;
      } else {
        c -= 0x30;
      }
      v = v * 10 + c;
    }
    return v;
  }

  /// Local wall-clock milliseconds for the matched header under [order],
  /// or NaN when the date is not valid in that order.
  double timestamp(DateOrder order) =>
      waTimestamp(order, c1, c2, c3, c1Digits, c3Digits, secondOfDay);
}

/// Local wall-clock milliseconds, or NaN for an invalid date.
double waTimestamp(
  DateOrder order,
  int c1,
  int c2,
  int c3,
  int c1Digits,
  int c3Digits,
  int secondOfDay,
) {
  int y, mo, d, yDigits;
  switch (order) {
    case DateOrder.dayMonthYear:
      d = c1;
      mo = c2;
      y = c3;
      yDigits = c3Digits;
    case DateOrder.monthDayYear:
      mo = c1;
      d = c2;
      y = c3;
      yDigits = c3Digits;
    case DateOrder.yearMonthDay:
      y = c1;
      mo = c2;
      d = c3;
      yDigits = c1Digits;
  }
  if (yDigits == 2) {
    y += 2000;
  } else if (yDigits != 4) {
    return double.nan;
  }
  if (mo < 1 || mo > 12 || d < 1 || d > daysInMonth(y, mo)) return double.nan;
  return daysFromCivil(y, mo, d) * msPerDay.toDouble() + secondOfDay * 1000.0;
}

int daysInMonth(int y, int m) {
  const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (m == 2 && (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0))) return 29;
  return days[m - 1];
}

/// Days since 1970-01-01 for a proleptic Gregorian date.
int daysFromCivil(int y, int m, int d) {
  final yy = m <= 2 ? y - 1 : y;
  final era = (yy >= 0 ? yy : yy - 399) ~/ 400;
  final yoe = yy - era * 400;
  final doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) ~/ 5 + d - 1;
  final doe = yoe * 365 + yoe ~/ 4 - yoe ~/ 100 + doy;
  return era * 146097 + doe - 719468;
}
