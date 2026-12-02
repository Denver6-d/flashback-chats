/// Arabic counted-noun agreement (docs/plan.md, section 8.4).
///
/// Sentences spell numbers out up to 100 and use digits above. Every sentence
/// template puts the number phrase in the genitive (after «بفارق», «خلال»,
/// «إلى»), so one form table is enough: «رسالتين», «ثلاث رسائل»,
/// «إحدى عشرة رسالة», «خمس وعشرين رسالة», «مئة رسالة».
library;

enum ArGender { masculine, feminine }

/// The forms of one countable noun.
class ArNoun {
  const ArNoun({
    required this.gender,
    required this.singular,
    required this.accusative,
    required this.dualNominative,
    required this.dualOblique,
    required this.plural,
  });

  final ArGender gender;

  /// Bare singular: «يوم», «رسالة». Used for 1, after «مئة» and after digits
  /// ending in 00, 01 or 02.
  final String singular;

  /// Indefinite accusative singular, used after 11 to 99: «يومًا», «رسالة».
  final String accusative;

  /// Dual standing alone on the card: «يومان», «رسالتان».
  final String dualNominative;

  /// Dual inside a sentence (genitive): «يومين», «رسالتين».
  final String dualOblique;

  /// Plural, used after 3 to 10: «أيام», «رسائل».
  final String plural;

  bool get isMasculine => gender == ArGender.masculine;
}

/// 3 to 10 before a masculine noun (the numeral takes ة).
const List<String> _withTa = [
  'ثلاثة', 'أربعة', 'خمسة', 'ستة', 'سبعة', 'ثمانية', 'تسعة', 'عشرة', //
];

/// 3 to 10 before a feminine noun.
const List<String> _withoutTa = [
  'ثلاث', 'أربع', 'خمس', 'ست', 'سبع', 'ثماني', 'تسع', 'عشر', //
];

/// 20 to 90, genitive.
const List<String> _tens = [
  'عشرين', 'ثلاثين', 'أربعين', 'خمسين', 'ستين', 'سبعين', 'ثمانين', 'تسعين', //
];

/// Western digits with thousands separators: 12,480.
String westernDigits(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// The noun form that follows a number written in digits.
String arNounAfterDigits(int n, ArNoun noun) {
  final r = n % 100;
  if (r >= 3 && r <= 10) return noun.plural;
  if (r >= 11) return noun.accusative;
  return noun.singular;
}

/// Digits and noun, always: «12,480 رسالة», «47 يومًا», «3 أيام».
String arCountDigits(int n, ArNoun noun) =>
    '${westernDigits(n)} ${arNounAfterDigits(n, noun)}';

/// A count standing alone on the card or in a sheet row. Digits from 3 up;
/// 0, 1 and 2 use the natural Arabic forms, which have no numeral:
/// «ولا يوم», «يوم واحد», «يومان».
String arCountCard(int n, ArNoun noun) {
  if (n == 0) return 'ولا ${noun.singular}';
  if (n == 1) return '${noun.singular} ${noun.isMasculine ? 'واحد' : 'واحدة'}';
  if (n == 2) return noun.dualNominative;
  return arCountDigits(n, noun);
}

/// A count inside a sentence, in the genitive: words up to 100, digits above.
String arCountWords(int n, ArNoun noun) {
  final m = noun.isMasculine;
  if (n <= 0) return 'لا ${noun.plural}';
  if (n == 1) return '${noun.singular} ${m ? 'واحد' : 'واحدة'}';
  if (n == 2) return noun.dualOblique;
  if (n <= 10) return '${(m ? _withTa : _withoutTa)[n - 3]} ${noun.plural}';
  if (n > 100) return arCountDigits(n, noun);
  if (n == 100) return 'مئة ${noun.singular}';
  return '${_elevenToNinetyNine(n, m)} ${noun.accusative}';
}

String _elevenToNinetyNine(int n, bool m) {
  if (n == 11) return m ? 'أحد عشر' : 'إحدى عشرة';
  if (n == 12) return m ? 'اثني عشر' : 'اثنتي عشرة';
  if (n < 20) {
    return m ? '${_withTa[n - 13]} عشر' : '${_withoutTa[n - 13]} عشرة';
  }
  final tens = _tens[n ~/ 10 - 2];
  final unit = n % 10;
  if (unit == 0) return tens;
  final String u;
  if (unit == 1) {
    u = m ? 'واحد' : 'إحدى';
  } else if (unit == 2) {
    u = m ? 'اثنين' : 'اثنتين';
  } else if (m) {
    u = _withTa[unit - 3];
  } else {
    // «ثماني» loses its ي when it stands alone in the genitive.
    u = unit == 8 ? 'ثمانٍ' : _withoutTa[unit - 3];
  }
  return '$u و$tens';
}
