import 'arabic_numbers.dart' show westernDigits;
import 'phrases.dart';

const Map<Counted, (String, String)> _nouns = {
  Counted.message: ('message', 'messages'),
  Counted.voiceMessage: ('voice message', 'voice messages'),
  Counted.laugh: ('laugh', 'laughs'),
  Counted.time: ('time', 'times'),
  Counted.day: ('day', 'days'),
  Counted.minute: ('minute', 'minutes'),
  Counted.hour: ('hour', 'hours'),
  Counted.clip: ('reel', 'reels'),
  Counted.reel: ('reel', 'reels'),
  Counted.photoSticker: ('photo or sticker', 'photos and stickers'),
};

const List<String> _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// English. Numbers are always digits; verbs do not change with gender.
class EnglishPhrases extends Phrases {
  const EnglishPhrases();

  @override
  String get languageCode => 'en';

  String _n(Person p) => isolate(p.name);

  // --- numbers and dates ---------------------------------------------------

  @override
  String digits(int n) => westernDigits(n);

  @override
  String unitAfterDigits(int n, Counted c) =>
      n == 1 ? _nouns[c]!.$1 : _nouns[c]!.$2;

  @override
  String countCard(int n, Counted c) => '${digits(n)} ${unitAfterDigits(n, c)}';

  @override
  String countWords(int n, Counted c) => countCard(n, c);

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

  /// English month names are long: the footer abbreviates them.
  @override
  String footerRange(String startIso, String endIso) {
    String short(String iso, {required bool year}) {
      final d = parseIsoDate(iso);
      final base = '${d.day} ${_months[d.month - 1].substring(0, 3)}';
      return year ? '$base ${d.year}' : base;
    }

    if (startIso == endIso) return short(endIso, year: true);
    final crossesYears = startIso.substring(0, 4) != endIso.substring(0, 4);
    return '${short(startIso, year: crossesYears)} – '
        '${short(endIso, year: true)}';
  }

  // --- card ------------------------------------------------------------------

  @override
  String periodLabel(Period period) => switch (period) {
    Period.lastWeek => 'Last week',
    Period.lastMonth => 'Last month',
    Period.lastYear => 'Last year',
    Period.wholeChat => 'Whole chat',
  };

  @override
  String sourceLabel(ChatSource source) => switch (source) {
    ChatSource.whatsapp => 'WhatsApp',
    ChatSource.instagram => 'Instagram',
  };

  @override
  String get and => '&';

  @override
  String mediaTileLabel(CardVariant variant) => switch (variant) {
    CardVariant.typed => 'Photos and stickers you shared',
    CardVariant.untyped => 'Media you shared',
    CardVariant.instagram => 'Reels you shared',
  };

  @override
  String get streakLabel => 'Longest streak';
  @override
  String get laughsLabel => 'Laughs';
  @override
  String get voiceLabel => 'Voice notes';
  @override
  String get mostActiveDayLabel => 'Busiest day';
  @override
  String get silentLabel => 'Silent days';
  @override
  String get fastestLabel => 'Fastest reply';
  @override
  String get footer => 'Make a Flashback for your chat';
  @override
  String get tie => 'Tie';

  @override
  String startsLabel(Gender? leader) => 'Starts more';

  @override
  String silentValue(int count, int windowDays) {
    if (count == 0) return 'None';
    if (isFewSilentDays(count, windowDays)) return '${digits(count)} only';
    return countCard(count, Counted.day);
  }

  @override
  String quoted(String word) => '“$word”';

  @override
  String replyDuration(int value, String unit) => unit == underMinuteUnit
      ? 'under a minute'
      : countCard(value < 1 ? 1 : value, durationUnit(unit));

  String _within(int value, String unit) => unit == underMinuteUnit
      ? 'in under a minute'
      : 'within ${countCard(value < 1 ? 1 : value, durationUnit(unit))}';

  @override
  String usuallyWithin(int value, String unit) {
    if (unit == underMinuteUnit) return 'Usually under a minute';
    final v = value < 1 ? 1 : value;
    return 'Usually within ${countCard(v, durationUnit(unit))}';
  }

  /// English is long for the strip, so the unit is abbreviated there.
  @override
  String stripWithin(int value, String unit) {
    if (unit == underMinuteUnit) return 'Usually under 1 min';
    final v = value < 1 ? 1 : value;
    return 'Usually within ${digits(v)} ${unit == 'hour' ? 'h' : 'min'}';
  }

  // --- sheet titles and headlines ----------------------------------------------

  @override
  String get messagesTitle => 'Messages';

  @override
  String mediaTitle(CardVariant variant) => switch (variant) {
    CardVariant.typed => 'Photos and stickers',
    CardVariant.untyped => 'Media',
    CardVariant.instagram => 'Reels',
  };

  @override
  String get streakTitle => 'Longest daily streak';
  @override
  String get laughsTitle => 'Laughs';
  @override
  String get voiceTitle => 'Voice messages';
  @override
  String get mostActiveDayTitle => 'Most active day';
  @override
  String get startsTitle => 'Who starts the conversation';
  @override
  String get silentTitle => 'Days without messages';
  @override
  String wordTitle(String word) => 'Your word ${quoted(word)}';
  @override
  String get fastestTitle => 'Who replies faster';

  @override
  String mediaHeadline(int n, CardVariant variant) => switch (variant) {
    CardVariant.typed => countCard(n, Counted.photoSticker),
    CardVariant.untyped => countCard(n, Counted.time),
    CardVariant.instagram => countCard(n, Counted.reel),
  };

  @override
  String startsHeadline(Person? leader) =>
      leader == null ? "It's a tie" : '${_n(leader)} starts more';

  @override
  String fastestHeadline(Person? winner) =>
      winner == null ? "It's a tie" : '${_n(winner)} replies faster';

  @override
  String silentHeadline(int count, int windowDays) {
    if (count == 0) return 'No silent days';
    final days = countCard(count, Counted.day);
    return isFewSilentDays(count, windowDays) ? 'Only $days' : days;
  }

  // --- sheet sentences -----------------------------------------------------------

  @override
  String moreMessages(Person leader, Person other, int diff) =>
      '${_n(leader)} sent ${digits(diff)} more '
      '${unitAfterDigits(diff, Counted.message)} than ${_n(other)}.';

  @override
  String moreMedia(Person leader, Person other, int diff, CardVariant variant) {
    final times = '${digits(diff)} more ${unitAfterDigits(diff, Counted.time)}';
    return switch (variant) {
      CardVariant.typed =>
        '${_n(leader)} sent photos and stickers $times than ${_n(other)}.',
      CardVariant.untyped =>
        '${_n(leader)} sent media $times than ${_n(other)}.',
      CardVariant.instagram =>
        '${_n(leader)} sent ${digits(diff)} more '
            '${unitAfterDigits(diff, Counted.clip)} than ${_n(other)}.',
    };
  }

  @override
  String moreLaughs(Person leader, Person other, int diff) =>
      '${_n(leader)} laughed ${digits(diff)} more '
      '${unitAfterDigits(diff, Counted.time)} than ${_n(other)}.';

  @override
  String moreVoice(Person leader, Person other, int diff) =>
      '${_n(leader)} sent ${digits(diff)} more '
      '${unitAfterDigits(diff, Counted.voiceMessage)} than ${_n(other)}.';

  @override
  String moreStarts(Person leader, Person other, int diff) =>
      '${_n(leader)} started the conversation ${digits(diff)} more '
      '${unitAfterDigits(diff, Counted.time)} than ${_n(other)}.';

  @override
  String moreWord(Person leader, Person other, int diff, String word) =>
      '${_n(leader)} wrote ${quoted(word)} ${digits(diff)} more '
      '${unitAfterDigits(diff, Counted.time)} than ${_n(other)}.';

  @override
  String get tieSentence => 'A perfect tie: the same number for each of you.';

  @override
  String get replyTieSentence => 'A tie: you both reply about as fast.';

  @override
  String noMedia(CardVariant variant) => switch (variant) {
    CardVariant.typed => 'No photos or stickers in this period.',
    CardVariant.untyped => 'No media in this period.',
    CardVariant.instagram => 'No reels in this period.',
  };

  @override
  String get noLaughs => 'No laughs in this period.';
  @override
  String get noVoice => 'No voice messages in this period.';
  @override
  String get noStarts =>
      'No new conversation started in this period: '
      'the chat never paused for a full 6 hours.';
  @override
  String noWord(String word) => 'Nobody wrote ${quoted(word)} in this period.';

  @override
  String streakSentence(
    int days,
    String startIso,
    String endIso, {
    bool year = false,
  }) {
    if (days <= 1) return 'Just one day: ${date(endIso, year: year)}.';
    return 'From ${date(startIso, year: year)} to '
        '${date(endIso, year: year)}, without a single silent day.';
  }

  @override
  String mostActiveDaySentence(int total) =>
      'You reached ${countCard(total, Counted.message)} in a single day!';

  @override
  String get noSilentDays => 'Not a single day went by without messages.';

  @override
  String andMore(int n) => 'and ${digits(n)} more';

  @override
  String replySentence(
    Person faster,
    int fasterValue,
    String fasterUnit,
    Person slower,
    int slowerValue,
    String slowerUnit,
  ) {
    return '${_n(faster)} usually replies ${_within(fasterValue, fasterUnit)}, '
        'and ${_n(slower)} ${_within(slowerValue, slowerUnit)}.';
  }

  @override
  String get replyNote =>
      "We measure the time from the other person's last message to the "
      'first reply, within the same conversation only. A reply after more '
      'than 6 hours is not counted.';

  @override
  String get untypedMediaNote =>
      'An Android export without media does not tell photos, stickers, '
      'videos and voice notes apart, so we counted them all together here.';
}
