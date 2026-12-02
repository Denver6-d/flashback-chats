import 'package:flashback/phrases/arabic_numbers.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback/phrases/phrases_ar.dart';
import 'package:flutter_test/flutter_test.dart';

/// The numbers every phrase is checked with (docs/plan.md, section 11).
const numbers = [0, 1, 2, 3, 10, 11, 12, 20, 21, 99, 100, 101];

void main() {
  final message = arNouns[Counted.message]!; // feminine
  final day = arNouns[Counted.day]!; // masculine

  group('inside a sentence: words up to 100, digits above', () {
    const feminine = {
      0: 'لا رسائل',
      1: 'رسالة واحدة',
      2: 'رسالتين',
      3: 'ثلاث رسائل',
      10: 'عشر رسائل',
      11: 'إحدى عشرة رسالة',
      12: 'اثنتي عشرة رسالة',
      20: 'عشرين رسالة',
      21: 'إحدى وعشرين رسالة',
      99: 'تسع وتسعين رسالة',
      100: 'مئة رسالة',
      101: '101 رسالة',
    };
    const masculine = {
      0: 'لا أيام',
      1: 'يوم واحد',
      2: 'يومين',
      3: 'ثلاثة أيام',
      10: 'عشرة أيام',
      11: 'أحد عشر يومًا',
      12: 'اثني عشر يومًا',
      20: 'عشرين يومًا',
      21: 'واحد وعشرين يومًا',
      99: 'تسعة وتسعين يومًا',
      100: 'مئة يوم',
      101: '101 يوم',
    };

    test('the tables cover every required number', () {
      expect(feminine.keys, numbers);
      expect(masculine.keys, numbers);
    });

    for (final n in numbers) {
      test('$n with a feminine noun', () {
        expect(arCountWords(n, message), feminine[n]);
      });
      test('$n with a masculine noun', () {
        expect(arCountWords(n, day), masculine[n]);
      });
    }

    test('the teens and the compound numbers, both genders', () {
      expect(arCountWords(13, message), 'ثلاث عشرة رسالة');
      expect(arCountWords(13, day), 'ثلاثة عشر يومًا');
      expect(arCountWords(18, message), 'ثماني عشرة رسالة');
      expect(arCountWords(18, day), 'ثمانية عشر يومًا');
      expect(arCountWords(19, message), 'تسع عشرة رسالة');
      expect(arCountWords(22, message), 'اثنتين وعشرين رسالة');
      expect(arCountWords(22, day), 'اثنين وعشرين يومًا');
      expect(arCountWords(25, message), 'خمس وعشرين رسالة');
      expect(arCountWords(25, day), 'خمسة وعشرين يومًا');
      expect(arCountWords(28, message), 'ثمانٍ وعشرين رسالة');
      expect(arCountWords(8, message), 'ثماني رسائل');
      expect(arCountWords(30, day), 'ثلاثين يومًا');
      expect(arCountWords(47, day), 'سبعة وأربعين يومًا');
      expect(arCountWords(90, message), 'تسعين رسالة');
    });

    test('above 100 the noun follows the last two digits', () {
      expect(arCountWords(102, day), '102 يوم');
      expect(arCountWords(103, day), '103 أيام');
      expect(arCountWords(110, message), '110 رسائل');
      expect(arCountWords(111, day), '111 يومًا');
      expect(arCountWords(200, day), '200 يوم');
      expect(arCountWords(12480, message), '12,480 رسالة');
    });
  });

  group('standing alone on the card: digits, natural forms for 0, 1, 2', () {
    const feminine = {
      0: 'ولا رسالة',
      1: 'رسالة واحدة',
      2: 'رسالتان',
      3: '3 رسائل',
      10: '10 رسائل',
      11: '11 رسالة',
      12: '12 رسالة',
      20: '20 رسالة',
      21: '21 رسالة',
      99: '99 رسالة',
      100: '100 رسالة',
      101: '101 رسالة',
    };
    const masculine = {
      0: 'ولا يوم',
      1: 'يوم واحد',
      2: 'يومان',
      3: '3 أيام',
      10: '10 أيام',
      11: '11 يومًا',
      12: '12 يومًا',
      20: '20 يومًا',
      21: '21 يومًا',
      99: '99 يومًا',
      100: '100 يوم',
      101: '101 يوم',
    };

    for (final n in numbers) {
      test('$n', () {
        expect(arCountCard(n, message), feminine[n]);
        expect(arCountCard(n, day), masculine[n]);
      });
    }

    test('the designs\' sample values', () {
      expect(arCountCard(47, day), '47 يومًا');
      expect(arCountCard(88, arNouns[Counted.time]!), '88 مرة');
      expect(arCountCard(8, arNouns[Counted.minute]!), '8 دقائق');
      expect(
        arCountCard(312, arNouns[Counted.voiceMessage]!),
        '312 رسالة صوتية',
      );
      // The design sample writes «1,204 ضحكة»; a number ending in 03 to 10
      // takes the plural, so the app writes «ضحكات» (flagged for copy review).
      expect(arCountCard(1204, arNouns[Counted.laugh]!), '1,204 ضحكات');
      expect(arCountCard(1211, arNouns[Counted.laugh]!), '1,211 ضحكة');
      expect(arCountDigits(12480, message), '12,480 رسالة');
    });
  });

  test('Western digits with thousands separators', () {
    expect(westernDigits(0), '0');
    expect(westernDigits(999), '999');
    expect(westernDigits(1000), '1,000');
    expect(westernDigits(12480), '12,480');
    expect(westernDigits(1234567), '1,234,567');
  });

  test('every noun has its five forms', () {
    for (final c in Counted.values) {
      final n = arNouns[c]!;
      expect(n.singular, isNotEmpty, reason: c.name);
      expect(n.accusative, isNotEmpty, reason: c.name);
      expect(n.dualNominative, isNotEmpty, reason: c.name);
      expect(n.dualOblique, isNotEmpty, reason: c.name);
      expect(n.plural, isNotEmpty, reason: c.name);
    }
  });
}
