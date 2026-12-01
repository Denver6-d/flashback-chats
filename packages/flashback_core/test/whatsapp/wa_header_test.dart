import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  final h = WaHeader();

  group('verified header shapes', () {
    test('Android Arabic: Arabic-Indic digits, RLM marks, Arabic comma', () {
      const line =
          '١\u{200F}/١٢\u{200F}/٢٠٢٦\u{60C} ٩:٠٠ م - Omar: هلا';
      expect(h.match(line), isTrue);
      expect(h.style, WaStyle.android);
      expect([h.c1, h.c2, h.c3], [1, 12, 2026]);
      expect(h.c3Digits, 4);
      expect(h.arabicDigits, isTrue);
      expect(h.twelveHour, isTrue);
      expect(h.hasSeconds, isFalse);
      expect(h.secondOfDay, 21 * 3600);
      expect(line.substring(h.restStart), 'Omar: هلا');
      expect(h.timestamp(DateOrder.dayMonthYear), at(2026, 12, 1, 21, 0));
    });

    test('Android English: 2-digit year, NNBSP before lowercase pm', () {
      const line = '12/1/26, 9:00\u{202F}pm - Omar: هلا';
      expect(h.match(line), isTrue);
      expect(h.style, WaStyle.android);
      expect([h.c1, h.c2, h.c3], [12, 1, 26]);
      expect(h.c3Digits, 2);
      expect(h.arabicDigits, isFalse);
      expect(line.substring(h.restStart), 'Omar: هلا');
      expect(h.timestamp(DateOrder.monthDayYear), at(2026, 12, 1, 21, 0));
    });

    test('iPhone Arabic: bracket, RLM after "[", seconds, NBSP before م', () {
      const line = '[\u{200F}12/1/26\u{60C} 9:00:19\u{A0}م] Name: هلا';
      expect(h.match(line), isTrue);
      expect(h.style, WaStyle.iphone);
      expect(h.hasSeconds, isTrue);
      expect(h.arabicDigits, isFalse);
      expect(line.substring(h.restStart), 'Name: هلا');
      expect(h.timestamp(DateOrder.monthDayYear), at(2026, 12, 1, 21, 0, 19));
    });

    test('iPhone non-text line: extra RLM before the bracket', () {
      const line =
          '\u{200F}[\u{200F}12/1/26\u{60C} 9:01:08\u{A0}م] Name: \u{200F}x';
      expect(h.match(line), isTrue);
      expect(h.style, WaStyle.iphone);
      expect(line.substring(h.restStart), 'Name: \u{200F}x');
    });
  });

  group('clock', () {
    int sod(String line) {
      expect(h.match(line), isTrue, reason: line);
      return h.secondOfDay;
    }

    test('12-hour edge cases', () {
      expect(sod('1/5/26, 12:00 AM - A: x'), 0);
      expect(sod('1/5/26, 12:30 am - A: x'), 30 * 60);
      expect(sod('1/5/26, 12:00 PM - A: x'), 12 * 3600);
      expect(sod('1/5/26, 1:00 p.m. - A: x'), 13 * 3600);
      expect(sod('1/5/26, 11:59 PM - A: x'), 23 * 3600 + 59 * 60);
      expect(sod('1/5/26, 9:00 ص - A: x'), 9 * 3600);
      expect(sod('1/5/26, 12:00 ص - A: x'), 0);
    });

    test('24-hour', () {
      expect(sod('05/01/2026, 00:05 - A: x'), 5 * 60);
      expect(sod('05/01/2026, 21:07 - A: x'), 21 * 3600 + 7 * 60);
      expect(h.twelveHour, isFalse);
      expect(sod('[05/01/2026, 21:07:15] A: x'), 21 * 3600 + 7 * 60 + 15);
    });

    test('impossible times are not headers', () {
      expect(h.match('05/01/2026, 24:00 - A: x'), isFalse);
      expect(h.match('05/01/2026, 21:60 - A: x'), isFalse);
      expect(h.match('1/5/26, 13:00 PM - A: x'), isFalse);
      expect(h.match('1/5/26, 0:30 AM - A: x'), isFalse);
    });
  });

  group('dates', () {
    test('order decides the reading', () {
      expect(h.match('3/4/26, 10:00 - A: x'), isTrue);
      expect(h.timestamp(DateOrder.dayMonthYear), at(2026, 4, 3, 10, 0));
      expect(h.timestamp(DateOrder.monthDayYear), at(2026, 3, 4, 10, 0));
    });

    test('year-month-day', () {
      expect(h.match('2026-01-05, 10:00 - A: x'), isTrue);
      expect(h.c1Digits, 4);
      expect(h.timestamp(DateOrder.yearMonthDay), at(2026, 1, 5, 10, 0));
    });

    test('invalid dates give NaN', () {
      expect(h.match('31/2/26, 10:00 - A: x'), isTrue);
      expect(h.timestamp(DateOrder.dayMonthYear).isNaN, isTrue);
      expect(h.timestamp(DateOrder.monthDayYear).isNaN, isTrue);
      expect(h.match('29/2/24, 10:00 - A: x'), isTrue);
      expect(h.timestamp(DateOrder.dayMonthYear), at(2024, 2, 29, 10, 0));
      expect(h.match('29/2/26, 10:00 - A: x'), isTrue);
      expect(h.timestamp(DateOrder.dayMonthYear).isNaN, isTrue);
    });

    test('other separators', () {
      expect(h.match('05.01.26, 21:07 - A: x'), isTrue);
      expect(h.timestamp(DateOrder.dayMonthYear), at(2026, 1, 5, 21, 7));
    });
  });

  test('lines that are not headers', () {
    for (final line in [
      '',
      'hello',
      'فديتني تركي',
      '😂😂😂',
      '12/1/26 was a good day - really',
      '12/1/26, 9:00 pm – Omar: en dash is not the separator',
      '[12/1/26, 9:00:19 PM]Name: no space after the bracket',
      'x 12/1/26, 9:00 pm - Omar: not at the start',
    ]) {
      expect(h.match(line), isFalse, reason: line);
    }
  });

  test('daysFromCivil matches DateTime', () {
    for (final d in [
      [1970, 1, 1],
      [2000, 2, 29],
      [2026, 12, 1],
      [2024, 12, 31],
      [1999, 3, 1],
    ]) {
      expect(daysFromCivil(d[0], d[1], d[2]),
          DateTime.utc(d[0], d[1], d[2]).millisecondsSinceEpoch ~/ msPerDay);
    }
  });
}
