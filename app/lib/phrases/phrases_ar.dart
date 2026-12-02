import 'arabic_numbers.dart';
import 'phrases.dart';

const _f = ArGender.feminine;
const _m = ArGender.masculine;

/// The Arabic forms of every counted noun.
const Map<Counted, ArNoun> arNouns = {
  Counted.message: ArNoun(
    gender: _f,
    singular: 'رسالة',
    accusative: 'رسالة',
    dualNominative: 'رسالتان',
    dualOblique: 'رسالتين',
    plural: 'رسائل',
  ),
  Counted.voiceMessage: ArNoun(
    gender: _f,
    singular: 'رسالة صوتية',
    accusative: 'رسالة صوتية',
    dualNominative: 'رسالتان صوتيتان',
    dualOblique: 'رسالتين صوتيتين',
    plural: 'رسائل صوتية',
  ),
  Counted.laugh: ArNoun(
    gender: _f,
    singular: 'ضحكة',
    accusative: 'ضحكة',
    dualNominative: 'ضحكتان',
    dualOblique: 'ضحكتين',
    plural: 'ضحكات',
  ),
  Counted.time: ArNoun(
    gender: _f,
    singular: 'مرة',
    accusative: 'مرة',
    dualNominative: 'مرتان',
    dualOblique: 'مرتين',
    plural: 'مرات',
  ),
  Counted.day: ArNoun(
    gender: _m,
    singular: 'يوم',
    accusative: 'يومًا',
    dualNominative: 'يومان',
    dualOblique: 'يومين',
    plural: 'أيام',
  ),
  Counted.minute: ArNoun(
    gender: _f,
    singular: 'دقيقة',
    accusative: 'دقيقة',
    dualNominative: 'دقيقتان',
    dualOblique: 'دقيقتين',
    plural: 'دقائق',
  ),
  Counted.hour: ArNoun(
    gender: _f,
    singular: 'ساعة',
    accusative: 'ساعة',
    dualNominative: 'ساعتان',
    dualOblique: 'ساعتين',
    plural: 'ساعات',
  ),
  // «صورة وستيكر»: one photo-or-sticker. 1 and 2 have their own wording
  // (see ArabicPhrases.countCard); digits follow the usual rules.
  Counted.photoSticker: ArNoun(
    gender: _f,
    singular: 'صورة وستيكر',
    accusative: 'صورة وستيكر',
    dualNominative: 'صورتان أو ستيكران',
    dualOblique: 'صورتين أو ستيكرين',
    plural: 'صور وستيكرز',
  ),
  // «ريلز» is borrowed and does not change: «3 ريلز», «11 ريلز».
  Counted.reel: ArNoun(
    gender: _m,
    singular: 'ريلز',
    accusative: 'ريلز',
    dualNominative: 'مقطعا ريلز',
    dualOblique: 'مقطعي ريلز',
    plural: 'ريلز',
  ),
  Counted.clip: ArNoun(
    gender: _m,
    singular: 'مقطع',
    accusative: 'مقطعًا',
    dualNominative: 'مقطعان',
    dualOblique: 'مقطعين',
    plural: 'مقاطع',
  ),
};

const List<String> _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// Arabic: light Modern Standard Arabic, with he/she agreement on verbs.
class ArabicPhrases extends Phrases {
  const ArabicPhrases();

  @override
  String get languageCode => 'ar';

  ArNoun _noun(Counted c) => arNouns[c]!;

  /// Picks the verb form for the person's gender.
  String _v(Person p, String he, String she) =>
      p.gender == Gender.he ? he : she;

  String _n(Person p) => isolate(p.name);

  // --- numbers and dates ---------------------------------------------------

  @override
  String digits(int n) => westernDigits(n);

  @override
  String unitAfterDigits(int n, Counted c) => arNounAfterDigits(n, _noun(c));

  @override
  String countCard(int n, Counted c) {
    // «ولا صورة ولا ستيكر», «صورة أو ستيكر واحد»: the general forms would
    // read «ولا صورة وستيكر».
    if (c == Counted.photoSticker && n == 0) return 'ولا صورة ولا ستيكر';
    if (c == Counted.photoSticker && n == 1) return 'صورة أو ستيكر واحد';
    return arCountCard(n, _noun(c));
  }

  @override
  String countWords(int n, Counted c) => arCountWords(n, _noun(c));

  @override
  String date(String iso, {bool year = false}) {
    final d = parseIsoDate(iso);
    final base = '${d.day} ${_months[d.month - 1]}';
    return year ? '$base ${d.year}' : base;
  }

  @override
  String dateRange(
    String startIso,
    String endIso,
    int days, {
    bool year = false,
  }) {
    if (days <= 1 || startIso == endIso) return date(startIso, year: year);
    final a = parseIsoDate(startIso);
    final b = parseIsoDate(endIso);
    final length = countCard(days, Counted.day);
    if (a.year == b.year && a.month == b.month) {
      return '${a.day}–${date(endIso, year: year)} ($length)';
    }
    final first = date(startIso, year: year && a.year != b.year);
    return '$first – ${date(endIso, year: year)} ($length)';
  }

  // --- card ------------------------------------------------------------------

  @override
  String periodLabel(Period period) => switch (period) {
    Period.lastWeek => 'آخر أسبوع',
    Period.lastMonth => 'آخر شهر',
    Period.lastYear => 'آخر سنة',
    Period.wholeChat => 'كل المحادثة',
  };

  @override
  String sourceLabel(ChatSource source) => switch (source) {
    ChatSource.whatsapp => 'واتساب',
    ChatSource.instagram => 'إنستغرام',
  };

  @override
  String get and => 'و';

  @override
  String mediaTileLabel(CardVariant variant) => switch (variant) {
    CardVariant.typed => 'صور وستيكرز أرسلتموها لبعض',
    CardVariant.untyped => 'وسائط أرسلتموها لبعض',
    CardVariant.instagram => 'ريلز أرسلتموها لبعض',
  };

  @override
  String get streakLabel => 'أطول سلسلة';
  @override
  String get laughsLabel => 'ضحكات';
  @override
  String get voiceLabel => 'صوتيات';
  @override
  String get mostActiveDayLabel => 'أكثر يوم';
  @override
  String get silentLabel => 'أيام الانقطاع';
  @override
  String get fastestLabel => 'الأسرع ردًا';
  @override
  String get footer => 'اصنع فلاش باك لمحادثتك';
  @override
  String get tie => 'تعادل';

  @override
  String startsLabel(Gender? leader) => switch (leader) {
    Gender.he => 'يبدأ أكثر',
    Gender.she => 'تبدأ أكثر',
    null => 'من يبدأ أكثر',
  };

  @override
  String silentValue(int count, int windowDays) {
    if (count == 0) return 'ولا يوم';
    if (isFewSilentDays(count, windowDays)) return '${digits(count)} فقط';
    return countCard(count, Counted.day);
  }

  @override
  String quoted(String word) => '«$word»';

  /// «خلال ثلاث دقائق» in a sentence, «في أقل من دقيقة» under a minute.
  String _withinWords(int value, String unit) => unit == underMinuteUnit
      ? 'في أقل من دقيقة'
      : 'خلال ${countWords(value < 1 ? 1 : value, durationUnit(unit))}';

  @override
  String usuallyWithin(int value, String unit) {
    if (unit == underMinuteUnit) return 'عادةً في أقل من دقيقة';
    final noun = _noun(durationUnit(unit));
    final String amount;
    if (value <= 1) {
      amount = noun.singular;
    } else if (value == 2) {
      amount = noun.dualOblique;
    } else {
      amount = arCountDigits(value, noun);
    }
    return 'عادةً خلال $amount';
  }

  @override
  String replyDuration(int value, String unit) => unit == underMinuteUnit
      ? 'أقل من دقيقة'
      : countCard(value < 1 ? 1 : value, durationUnit(unit));

  // --- sheet titles and headlines ----------------------------------------------

  @override
  String get messagesTitle => 'الرسائل';

  @override
  String mediaTitle(CardVariant variant) => switch (variant) {
    CardVariant.typed => 'الصور والستيكرز',
    CardVariant.untyped => 'الوسائط',
    CardVariant.instagram => 'الريلز',
  };

  @override
  String get streakTitle => 'أطول سلسلة يومية';
  @override
  String get laughsTitle => 'الضحكات';
  @override
  String get voiceTitle => 'الرسائل الصوتية';
  @override
  String get mostActiveDayTitle => 'أكثر يوم نشاطًا';
  @override
  String get startsTitle => 'من يبدأ المحادثة';
  @override
  String get silentTitle => 'أيام الانقطاع';
  @override
  String wordTitle(String word) => 'كلمتكم ${quoted(word)}';
  @override
  String get fastestTitle => 'من يرد أسرع';

  @override
  String mediaHeadline(int n, CardVariant variant) => switch (variant) {
    CardVariant.typed => countCard(n, Counted.photoSticker),
    CardVariant.untyped => countCard(n, Counted.time),
    CardVariant.instagram => countCard(n, Counted.reel),
  };

  @override
  String startsHeadline(Person? leader) =>
      leader == null ? tie : '${_n(leader)} ${_v(leader, 'يبدأ', 'تبدأ')} أكثر';

  @override
  String fastestHeadline(Person? winner) =>
      winner == null ? tie : '${_n(winner)} ${_v(winner, 'يرد', 'ترد')} أسرع';

  @override
  String silentHeadline(int count, int windowDays) {
    if (count == 0) return 'ولا يوم واحد';
    final days = countCard(count, Counted.day);
    return isFewSilentDays(count, windowDays) ? '$days فقط' : days;
  }

  // --- sheet sentences -----------------------------------------------------------

  String _more(
    Person l,
    Person o,
    String he,
    String she,
    String what,
    int diff,
    Counted c,
  ) {
    final middle = what.isEmpty ? '' : ' $what';
    return '${_v(l, he, she)} ${_n(l)}$middle أكثر من ${_n(o)}، '
        'بفارق ${countWords(diff, c)}.';
  }

  @override
  String moreMessages(Person leader, Person other, int diff) =>
      _more(leader, other, 'أرسل', 'أرسلت', 'رسائل', diff, Counted.message);

  @override
  String moreMedia(Person leader, Person other, int diff, CardVariant variant) {
    return switch (variant) {
      CardVariant.typed => _more(
        leader,
        other,
        'أرسل',
        'أرسلت',
        'صورًا وستيكرز',
        diff,
        Counted.time,
      ),
      CardVariant.untyped => _more(
        leader,
        other,
        'أرسل',
        'أرسلت',
        'وسائط',
        diff,
        Counted.time,
      ),
      CardVariant.instagram => _more(
        leader,
        other,
        'أرسل',
        'أرسلت',
        'ريلز',
        diff,
        Counted.clip,
      ),
    };
  }

  @override
  String moreLaughs(Person leader, Person other, int diff) =>
      _more(leader, other, 'ضحك', 'ضحكت', '', diff, Counted.time);

  @override
  String moreVoice(Person leader, Person other, int diff) => _more(
    leader,
    other,
    'أرسل',
    'أرسلت',
    'رسائل صوتية',
    diff,
    Counted.message,
  );

  @override
  String moreStarts(Person leader, Person other, int diff) =>
      _more(leader, other, 'بدأ', 'بدأت', 'المحادثة', diff, Counted.time);

  @override
  String moreWord(Person leader, Person other, int diff, String word) =>
      _more(leader, other, 'كتب', 'كتبت', quoted(word), diff, Counted.time);

  @override
  String get tieSentence => 'تعادل تام: العدد نفسه لكل منكما.';

  @override
  String get replyTieSentence => 'تعادل: كلاكما يرد بالسرعة نفسها تقريبًا.';

  @override
  String noMedia(CardVariant variant) => switch (variant) {
    CardVariant.typed => 'لا صور ولا ستيكرز في هذه الفترة.',
    CardVariant.untyped => 'لا وسائط في هذه الفترة.',
    CardVariant.instagram => 'لا ريلز في هذه الفترة.',
  };

  @override
  String get noLaughs => 'لا ضحكات في هذه الفترة.';
  @override
  String get noVoice => 'لا رسائل صوتية في هذه الفترة.';
  @override
  String get noStarts =>
      'لا بدايات جديدة في هذه الفترة: لم يتوقف الكلام 6 ساعات كاملة.';
  @override
  String noWord(String word) => 'لم يكتب أحد ${quoted(word)} في هذه الفترة.';

  @override
  String streakSentence(
    int days,
    String startIso,
    String endIso, {
    bool year = false,
  }) {
    if (days <= 1) return 'يوم واحد فقط: ${date(endIso, year: year)}.';
    return 'من ${date(startIso, year: year)} إلى ${date(endIso, year: year)}، '
        'بلا يوم واحد من الصمت.';
  }

  @override
  String mostActiveDaySentence(int total) =>
      'وصلتم إلى ${countWords(total, Counted.message)} في يوم واحد!';

  @override
  String get noSilentDays => 'لم يمرّ يوم واحد بلا رسائل.';

  @override
  String andMore(int n) => 'و${digits(n)} أخرى';

  @override
  String replySentence(
    Person faster,
    int fasterValue,
    String fasterUnit,
    Person slower,
    int slowerValue,
    String slowerUnit,
  ) {
    return '${_v(faster, 'يرد', 'ترد')} ${_n(faster)} عادةً '
        '${_withinWords(fasterValue, fasterUnit)}، '
        'و${_v(slower, 'يرد', 'ترد')} ${_n(slower)} '
        '${_withinWords(slowerValue, slowerUnit)}.';
  }

  @override
  String get replyNote =>
      'نحسب الوقت من آخر رسالة للطرف الآخر حتى أول رد، داخل المحادثة نفسها '
      'فقط. الرد بعد أكثر من 6 ساعات لا يُحسب.';

  @override
  String get untypedMediaNote =>
      'ملف أندرويد بدون وسائط لا يفرّق بين الصور والستيكرز والفيديو والصوت، '
      'فجمعناها كلها هنا.';
}
