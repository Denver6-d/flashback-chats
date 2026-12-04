import 'package:flashback_core/flashback_core.dart';

import 'phrases_ar.dart';
import 'phrases_en.dart';

export 'package:flashback_core/flashback_core.dart'
    show CardVariant, ChatSource, Period;

/// He or she: asked for each side on the setup screen, never guessed.
enum Gender { he, she }

/// One side of the chat as shown on the card: a display name and a gender.
class Person {
  const Person(this.name, this.gender);
  final String name;
  final Gender gender;
}

/// Things that get counted in a phrase.
enum Counted {
  message,
  voiceMessage,
  laugh,
  time,
  day,
  minute,
  hour,

  /// A reel, counted in a sentence («بفارق ثلاثة مقاطع»).
  clip,

  /// A reel on the card and in headlines («1,700 ريلز»).
  reel,

  /// One photo or sticker («3 صور وستيكرز»).
  photoSticker,
}

/// The units of the core's reply times and waits.
Counted durationUnit(String unit) => switch (unit) {
  'day' => Counted.day,
  'hour' => Counted.hour,
  _ => Counted.minute,
};

/// The core's unit for a time under one minute («أقل من دقيقة»).
const String underMinuteUnit = 'underMinute';

/// Silent days are "only a few" when they are at most a tenth of the window.
bool isFewSilentDays(int count, int windowDays) =>
    count > 0 && count * 10 <= windowDays;

/// Wraps a name in Unicode isolates (FSI … PDI) so a Latin name inside an
/// Arabic sentence, or the reverse, does not scramble the word order.
String isolate(String name) => '\u{2068}$name\u{2069}';

/// Every piece of text on the result card and in its bottom sheets, in one
/// language. Screens' fixed labels live in the ARB files instead.
///
/// Rule (docs/plan.md, section 8.4): the card always uses Western digits;
/// Arabic sentences spell numbers out up to 100 and use digits above.
abstract class Phrases {
  const Phrases();

  factory Phrases.of(String languageCode) =>
      languageCode == 'ar' ? const ArabicPhrases() : const EnglishPhrases();

  String get languageCode;

  // --- numbers and dates ---------------------------------------------------

  /// Western digits with separators: 12,480.
  String digits(int n);

  /// The noun alone, in the form that follows [n] written in digits.
  String unitAfterDigits(int n, Counted c);

  /// A count standing alone on the card or in a sheet row.
  String countCard(int n, Counted c);

  /// A count inside a sentence.
  String countWords(int n, Counted c);

  /// "14 February"; with [year], "14 February 2026". [iso] is `YYYY-MM-DD`.
  String date(String iso, {bool year = false});

  /// One entry of the silent-days list: a single day or a range with its
  /// length.
  String dateRange(
    String startIso,
    String endIso,
    int days, {
    bool year = false,
  });

  /// The dates the card covers, for its footer: always with the year on the
  /// end date, and on the start date when the two years differ.
  String footerRange(String startIso, String endIso) {
    if (startIso == endIso) return date(endIso, year: true);
    final crossesYears = startIso.substring(0, 4) != endIso.substring(0, 4);
    return '${date(startIso, year: crossesYears)} – ${date(endIso, year: true)}';
  }

  // --- card ------------------------------------------------------------------

  String periodLabel(Period period);
  String sourceLabel(ChatSource source);

  /// The badge on the card of a sample chat that ships with the app.
  String get sampleChat;

  /// The word between the two names: «و» / "&".
  String get and;
  String mediaTileLabel(CardVariant variant);
  String get streakLabel;
  String get laughsLabel;
  String get voiceLabel;
  String get mostActiveDayLabel;
  String get silentLabel;
  String get fastestLabel;
  String get footer;
  String get tie;

  /// Label of the "who starts" tile; agrees with the leader's gender.
  String startsLabel(Gender? leader);
  String silentValue(int count, int windowDays);

  /// The custom word in quotation marks.
  String quoted(String word);

  /// A whole percentage: «97%».
  String percent(int value) => '$value%';

  /// The card's strip: the share of replies within an hour.
  String stripShare(int percent);

  /// A reply time or a wait: «أقل من دقيقة», «3 دقائق», «يومان».
  String replyDuration(int value, String unit);

  // --- sheet titles and headlines ----------------------------------------------

  String get messagesTitle;
  String mediaTitle(CardVariant variant);
  String get streakTitle;
  String get laughsTitle;
  String get voiceTitle;
  String get mostActiveDayTitle;
  String get startsTitle;
  String get silentTitle;
  String wordTitle(String word);
  String get fastestTitle;

  String mediaHeadline(int n, CardVariant variant);
  String startsHeadline(Person? leader);
  String fastestHeadline(Person? winner);
  String silentHeadline(int count, int windowDays);

  // --- sheet sentences -----------------------------------------------------------

  String moreMessages(Person leader, Person other, int diff);
  String moreMedia(Person leader, Person other, int diff, CardVariant variant);
  String moreLaughs(Person leader, Person other, int diff);
  String moreVoice(Person leader, Person other, int diff);
  String moreStarts(Person leader, Person other, int diff);
  String moreWord(Person leader, Person other, int diff, String word);

  /// Both people have the same, non-zero count.
  String get tieSentence;

  /// The reply sheet when the two shares are too close to name a winner.
  String get replyTieSentence;
  String noMedia(CardVariant variant);
  String get noLaughs;
  String get noVoice;
  String get noStarts;
  String noWord(String word);

  String streakSentence(
    int days,
    String startIso,
    String endIso, {
    bool year = false,
  });
  String mostActiveDaySentence(int total);
  String get noSilentDays;
  String andMore(int n);

  /// One person's usual reply time while chatting.
  String usualReply(Person person, int value, String unit);

  /// The longest wait before [late], who is named, replied; [from] is the
  /// formatted date the wait began.
  String longestWait(Person late, int value, String unit, String from);

  /// The shares were too close; fewer waits over 24 hours named the winner.
  String replyByLongWaits(Person winner, int few, Person other, int many);

  String get replyNote;
  String get untypedMediaNote;
}

/// Splits `YYYY-MM-DD`.
({int year, int month, int day}) parseIsoDate(String iso) {
  final p = iso.split('-');
  return (year: int.parse(p[0]), month: int.parse(p[1]), day: int.parse(p[2]));
}
