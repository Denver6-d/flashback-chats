import '../model/chat_meta.dart';

/// The two header layouts WhatsApp writes (docs/whatsapp-formats.md, section 2).
enum WaStyle {
  /// `date, time - Name: text`
  android,

  /// `[date, time:ss] Name: text`
  iphone,
}

const int msPerDay = 86400000;

/// Reusable header matcher. [match] fills the fields and returns true when the
/// line starts with a syntactically valid WhatsApp header of either style:
///
/// - Android: `date[,] time[ am/pm] - rest`
/// - iPhone: `[date[,] time[:ss][ am/pm]] rest`
///
/// Only the header region is normalized: direction marks are skipped, NBSP and
/// NNBSP count as spaces, Arabic-Indic and Persian digits are read as digits,
/// and the Arabic comma is accepted. The rest of the line is left untouched.
///
/// This is a hand-written scanner rather than a regular expression: it runs on
/// every line of the file and is about twenty times faster.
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

  // Scanner state.
  String _s = '';
  int _i = 0;
  int _n = 0;
  int _count = 0; // digits read by the last _number call

  bool match(String line) {
    final n = line.length;
    if (n < 12) return false;
    _s = line;
    _n = n;
    _i = 0;
    arabicDigits = false;

    _skipMarks();
    final bracket = _peek() == 0x5B; // [
    if (bracket) {
      _i++;
      _skipMarks();
    }

    // Date: 1-4 digits, separator, 1-2 digits, separator, 1-4 digits.
    final a = _number(4);
    if (a < 0) return false;
    final aDigits = _count;
    _skipMarks();
    if (!_dateSeparator()) return false;
    _skipMarks();
    final b = _number(2);
    if (b < 0) return false;
    _skipMarks();
    if (!_dateSeparator()) return false;
    _skipMarks();
    final c = _number(4);
    if (c < 0) return false;
    final cDigits = _count;
    _skipMarks();

    // Optional comma (ASCII or Arabic), then at least one space.
    var ch = _peek();
    if (ch == 0x2C || ch == 0x060C) _i++;
    final spaceStart = _i;
    _skipSpaces();
    if (_i == spaceStart) return false;
    _skipMarks();

    // Time: 1-2 digits, ':' or '.', exactly 2 digits, optional seconds.
    var hour = _number(2);
    if (hour < 0) return false;
    ch = _peek();
    if (ch != 0x3A && ch != 0x2E) return false;
    _i++;
    final minute = _number(2);
    if (minute < 0 || _count != 2) return false;
    var second = 0;
    hasSeconds = false;
    ch = _peek();
    if (ch == 0x3A || ch == 0x2E) {
      final save = _i;
      _i++;
      final sec = _number(2);
      if (sec >= 0 && _count == 2) {
        second = sec;
        hasSeconds = true;
      } else {
        _i = save;
      }
    }

    // Optional am / pm / a.m. / p.m. / ص / م, after optional spaces and marks.
    twelveHour = false;
    final beforeAmPm = _i;
    _skipSpaces();
    _skipMarks();
    ch = _peek();
    var isPm = false;
    if (ch == 0x0635 || ch == 0x0645) {
      twelveHour = true;
      isPm = ch == 0x0645;
      _i++;
    } else if (ch == 0x61 || ch == 0x41 || ch == 0x70 || ch == 0x50) {
      var j = _i + 1;
      if (j < n && line.codeUnitAt(j) == 0x2E) j++;
      if (j < n) {
        final m = line.codeUnitAt(j);
        if (m == 0x6D || m == 0x4D) {
          j++;
          if (j < n && line.codeUnitAt(j) == 0x2E) j++;
          twelveHour = true;
          isPm = ch == 0x70 || ch == 0x50;
          _i = j;
        }
      }
    }
    if (!twelveHour) _i = beforeAmPm;
    _skipMarks();

    // Closing: " - " on Android, "] " on the iPhone.
    if (bracket) {
      if (_peek() != 0x5D) return false;
      _i++;
      if (!_isSpace(_peek())) return false;
      _i++;
    } else {
      if (!_isSpace(_peek())) return false;
      _i++;
      if (_peek() != 0x2D) return false;
      _i++;
      if (!_isSpace(_peek())) return false;
      _i++;
    }

    if (twelveHour) {
      if (hour < 1 || hour > 12) return false;
      if (isPm) {
        if (hour != 12) hour += 12;
      } else if (hour == 12) {
        hour = 0;
      }
    }
    if (hour > 23 || minute > 59 || second > 59) return false;

    style = bracket ? WaStyle.iphone : WaStyle.android;
    c1 = a;
    c2 = b;
    c3 = c;
    c1Digits = aDigits;
    c3Digits = cDigits;
    secondOfDay = (hour * 60 + minute) * 60 + second;
    restStart = _i;
    return true;
  }

  int _peek() => _i < _n ? _s.codeUnitAt(_i) : -1;

  static bool _isSpace(int c) => c == 0x20 || c == 0xA0 || c == 0x202F;

  void _skipSpaces() {
    while (_i < _n && _isSpace(_s.codeUnitAt(_i))) {
      _i++;
    }
  }

  /// Skips LRM, RLM, embeddings, isolates and BOM.
  void _skipMarks() {
    while (_i < _n) {
      final c = _s.codeUnitAt(_i);
      if (c < 0x200E) return;
      if (c == 0x200E ||
          c == 0x200F ||
          (c >= 0x202A && c <= 0x202E) ||
          (c >= 0x2066 && c <= 0x2069) ||
          c == 0xFEFF) {
        _i++;
      } else {
        return;
      }
    }
  }

  bool _dateSeparator() {
    final c = _peek();
    if (c == 0x2F || c == 0x2E || c == 0x2D) {
      _i++;
      return true;
    }
    return false;
  }

  /// Reads 1 to [max] digits (ASCII, Arabic-Indic or Persian). Returns the
  /// value, or -1 when there is no digit. Sets [_count].
  int _number(int max) {
    var v = 0, count = 0;
    while (count < max && _i < _n) {
      var c = _s.codeUnitAt(_i);
      if (c >= 0x30 && c <= 0x39) {
        c -= 0x30;
      } else if (c >= 0x0660 && c <= 0x0669) {
        c -= 0x0660;
        arabicDigits = true;
      } else if (c >= 0x06F0 && c <= 0x06F9) {
        c -= 0x06F0;
        arabicDigits = true;
      } else {
        break;
      }
      v = v * 10 + c;
      count++;
      _i++;
    }
    _count = count;
    return count == 0 ? -1 : v;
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
