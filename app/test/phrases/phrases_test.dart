import 'package:flashback/phrases/phrases.dart';
import 'package:flutter_test/flutter_test.dart';

/// Removes the invisible isolate marks around names, for readable checks.
String plain(String s) => s.replaceAll(RegExp('[\u{2068}\u{2069}]'), '');

const ali = Person('علي', Gender.he);
const sara = Person('سارة', Gender.she);

void main() {
  final ar = Phrases.of('ar');
  final en = Phrases.of('en');

  test('the factory picks the language', () {
    expect(ar.languageCode, 'ar');
    expect(en.languageCode, 'en');
    expect(Phrases.of('fr').languageCode, 'en');
  });

  group('Arabic "more than" sentence: number x noun gender x he/she', () {
    // The number phrase, for a feminine noun (رسالة) and a masculine one
    // (مقطع), in the genitive after «بفارق».
    const feminine = {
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
      1: 'مقطع واحد',
      2: 'مقطعين',
      3: 'ثلاثة مقاطع',
      10: 'عشرة مقاطع',
      11: 'أحد عشر مقطعًا',
      12: 'اثني عشر مقطعًا',
      20: 'عشرين مقطعًا',
      21: 'واحد وعشرين مقطعًا',
      99: 'تسعة وتسعين مقطعًا',
      100: 'مئة مقطع',
      101: '101 مقطع',
    };

    feminine.forEach((n, phrase) {
      test('$n, feminine noun', () {
        expect(
          plain(ar.moreMessages(ali, sara, n)),
          'أرسل علي رسائل أكثر من سارة، بفارق $phrase.',
        );
        expect(
          plain(ar.moreMessages(sara, ali, n)),
          'أرسلت سارة رسائل أكثر من علي، بفارق $phrase.',
        );
      });
    });

    masculine.forEach((n, phrase) {
      test('$n, masculine noun', () {
        expect(
          plain(ar.moreMedia(ali, sara, n, CardVariant.instagram)),
          'أرسل علي ريلز أكثر من سارة، بفارق $phrase.',
        );
        expect(
          plain(ar.moreMedia(sara, ali, n, CardVariant.instagram)),
          'أرسلت سارة ريلز أكثر من علي، بفارق $phrase.',
        );
      });
    });

    test('zero is never a "more than" sentence: it is a tie or nothing', () {
      expect(ar.tieSentence, 'تعادل تام: العدد نفسه لكل منكما.');
      expect(ar.countWords(0, Counted.message), 'لا رسائل');
      expect(ar.countWords(0, Counted.clip), 'لا مقاطع');
    });
  });

  group('Arabic verbs agree with he / she', () {
    test('every sentence', () {
      expect(
        plain(ar.moreLaughs(ali, sara, 5)),
        'ضحك علي أكثر من سارة، بفارق خمس مرات.',
      );
      expect(
        plain(ar.moreLaughs(sara, ali, 264)),
        'ضحكت سارة أكثر من علي، بفارق 264 مرة.',
      );
      expect(
        plain(ar.moreVoice(ali, sara, 90)),
        'أرسل علي رسائل صوتية أكثر من سارة، بفارق تسعين رسالة.',
      );
      expect(
        plain(ar.moreVoice(sara, ali, 1)),
        'أرسلت سارة رسائل صوتية أكثر من علي، بفارق رسالة واحدة.',
      );
      expect(
        plain(ar.moreStarts(ali, sara, 2)),
        'بدأ علي المحادثة أكثر من سارة، بفارق مرتين.',
      );
      expect(
        plain(ar.moreStarts(sara, ali, 61)),
        'بدأت سارة المحادثة أكثر من علي، بفارق إحدى وستين مرة.',
      );
      expect(
        plain(ar.moreWord(ali, sara, 34, 'صباح الخير')),
        'كتب علي «صباح الخير» أكثر من سارة، بفارق أربع وثلاثين مرة.',
      );
      expect(
        plain(ar.moreWord(sara, ali, 3, 'صباح الخير')),
        'كتبت سارة «صباح الخير» أكثر من علي، بفارق ثلاث مرات.',
      );
      expect(
        plain(ar.moreMedia(ali, sara, 106, CardVariant.typed)),
        'أرسل علي صورًا وستيكرز أكثر من سارة، بفارق 106 مرات.',
      );
      expect(
        plain(ar.moreMedia(sara, ali, 12, CardVariant.untyped)),
        'أرسلت سارة وسائط أكثر من علي، بفارق اثنتي عشرة مرة.',
      );
    });

    test('headlines and the tile label', () {
      expect(plain(ar.startsHeadline(ali)), 'علي يبدأ أكثر');
      expect(plain(ar.startsHeadline(sara)), 'سارة تبدأ أكثر');
      expect(ar.startsHeadline(null), 'تعادل');
      expect(plain(ar.fastestHeadline(ali)), 'علي يرد أسرع');
      expect(plain(ar.fastestHeadline(sara)), 'سارة ترد أسرع');
      expect(ar.fastestHeadline(null), 'تعادل');
      expect(ar.startsLabel(Gender.he), 'يبدأ أكثر');
      expect(ar.startsLabel(Gender.she), 'تبدأ أكثر');
      expect(ar.startsLabel(null), 'من يبدأ أكثر');
    });

    test('reply lines of the sheet, and the tie sentence', () {
      expect(
        ar.usualReply(ali, 0, underMinuteUnit),
        'وقت رده المعتاد أثناء المحادثة: أقل من دقيقة',
      );
      expect(
        ar.usualReply(sara, 2, 'hour'),
        'وقت ردها المعتاد أثناء المحادثة: ساعتان',
      );
      expect(
        plain(ar.longestWait(ali, 2, 'day', '12 مارس')),
        'أطول انتظار قبل رد علي: يومان، بدأ في 12 مارس',
      );
      expect(
        plain(ar.longestWait(sara, 11, 'day', '12 مارس 2026')),
        'أطول انتظار قبل رد سارة: 11 يومًا، بدأ في 12 مارس 2026',
      );
      expect(
        plain(ar.replyByLongWaits(sara, 0, ali, 14)),
        'النسبتان متقاربتان جدًا، فحُسمت بعدد الردود بعد أكثر من 24 ساعة: '
        'سارة 0، علي 14.',
      );
      expect(
        ar.replyTieSentence,
        'تعادل: نسبة الردود خلال ساعة متقاربة جدًا بينكما.',
      );
      expect(
        ar.replyNote,
        'نحسب نسبة الردود التي وصلت خلال ساعة من أول رسالة بقيت بلا رد. '
        'بداية محادثة جديدة لا تُعدّ ردًا.',
      );
    });
  });

  group('Arabic card text', () {
    test('labels', () {
      expect(ar.periodLabel(Period.lastWeek), 'آخر أسبوع');
      expect(ar.periodLabel(Period.lastMonth), 'آخر شهر');
      expect(ar.periodLabel(Period.lastYear), 'آخر سنة');
      expect(ar.periodLabel(Period.wholeChat), 'كل المحادثة');
      expect(ar.sourceLabel(ChatSource.whatsapp), 'واتساب');
      expect(ar.sourceLabel(ChatSource.instagram), 'إنستغرام');
      expect(
        ar.mediaTileLabel(CardVariant.typed),
        'صور وستيكرز أرسلتموها لبعض',
      );
      expect(ar.mediaTileLabel(CardVariant.untyped), 'وسائط أرسلتموها لبعض');
      expect(ar.mediaTileLabel(CardVariant.instagram), 'ريلز أرسلتموها لبعض');
      expect(ar.footer, 'اصنع فلاش باك لمحادثتك');
      expect(ar.fastestLabel, 'الأسرع ردًا');
      expect(ar.quoted('صباح الخير'), '«صباح الخير»');
    });

    test('the card always uses digits', () {
      expect(ar.countCard(47, Counted.day), '47 يومًا');
      expect(ar.countCard(88, Counted.time), '88 مرة');
      expect(ar.unitAfterDigits(12480, Counted.message), 'رسالة');
      expect(ar.unitAfterDigits(5, Counted.message), 'رسائل');
      expect(ar.digits(12480), '12,480');
      expect(ar.percent(97), '97%');
      expect(ar.stripShare(97), '97% خلال ساعة');
      expect(ar.stripShare(0), '0% خلال ساعة');
      // Under a minute is never "1 minute" (owner report, 2 Dec 2026).
      expect(ar.replyDuration(0, underMinuteUnit), 'أقل من دقيقة');
      expect(ar.replyDuration(1, 'minute'), 'دقيقة واحدة');
      expect(ar.replyDuration(8, 'minute'), '8 دقائق');
      expect(ar.replyDuration(25, 'hour'), '25 ساعة');
      expect(ar.replyDuration(3, 'day'), '3 أيام');
    });

    test('silent days: none, a few, many', () {
      expect(ar.silentValue(0, 365), 'ولا يوم');
      expect(ar.silentValue(3, 365), '3 فقط');
      expect(ar.silentValue(36, 365), '36 فقط');
      expect(ar.silentValue(37, 365), '37 يومًا');
      expect(ar.silentValue(4, 7), '4 أيام');
      expect(ar.silentHeadline(0, 365), 'ولا يوم واحد');
      expect(ar.silentHeadline(3, 365), '3 أيام فقط');
      expect(ar.silentHeadline(1, 365), 'يوم واحد فقط');
      expect(ar.silentHeadline(120, 365), '120 يومًا');
    });

    test('media headline per card', () {
      expect(ar.mediaHeadline(586, CardVariant.typed), '586 صورة وستيكر');
      // The same number rules as everything else (owner report, 2 Dec 2026).
      const typed = {
        0: 'ولا صورة ولا ستيكر',
        1: 'صورة أو ستيكر واحد',
        2: 'صورتان أو ستيكران',
        3: '3 صور وستيكرز',
        10: '10 صور وستيكرز',
        11: '11 صورة وستيكر',
        100: '100 صورة وستيكر',
        101: '101 صورة وستيكر',
        103: '103 صور وستيكرز',
      };
      typed.forEach((n, text) {
        expect(ar.mediaHeadline(n, CardVariant.typed), text, reason: '$n');
      });
      expect(ar.mediaHeadline(0, CardVariant.instagram), 'ولا ريلز');
      expect(ar.mediaHeadline(1, CardVariant.instagram), 'ريلز واحد');
      expect(ar.mediaHeadline(3, CardVariant.instagram), '3 ريلز');
      expect(ar.mediaHeadline(0, CardVariant.untyped), 'ولا مرة');
      expect(ar.mediaHeadline(3, CardVariant.untyped), '3 مرات');
      expect(ar.mediaHeadline(898, CardVariant.untyped), '898 مرة');
      expect(ar.mediaHeadline(1700, CardVariant.instagram), '1,700 ريلز');
    });
  });

  group('Arabic dates', () {
    test('day and month, optional year', () {
      expect(ar.date('2026-02-14'), '14 فبراير');
      expect(ar.date('2026-03-03', year: true), '3 مارس 2026');
      expect(ar.date('2025-12-31'), '31 ديسمبر');
    });

    test('ranges', () {
      expect(ar.dateRange('2026-06-12', '2026-06-12', 1), '12 يونيو');
      expect(ar.dateRange('2026-03-03', '2026-03-09', 7), '3–9 مارس (7 أيام)');
      expect(
        ar.dateRange('2026-02-28', '2026-03-01', 2),
        '28 فبراير – 1 مارس (يومان)',
      );
      expect(
        ar.dateRange('2025-12-30', '2026-01-02', 4, year: true),
        '30 ديسمبر 2025 – 2 يناير 2026 (4 أيام)',
      );
      expect(
        ar.dateRange('2026-03-03', '2026-03-09', 7, year: true),
        '3–9 مارس 2026 (7 أيام)',
      );
    });

    test('sentences with dates', () {
      expect(
        ar.streakSentence(47, '2026-03-03', '2026-04-18'),
        'من 3 مارس إلى 18 أبريل، بلا يوم واحد من الصمت.',
      );
      expect(
        ar.streakSentence(1, '2026-03-03', '2026-03-03'),
        'يوم واحد فقط: 3 مارس.',
      );
      expect(ar.mostActiveDaySentence(612), 'وصلتم إلى 612 رسالة في يوم واحد!');
      expect(
        ar.mostActiveDaySentence(25),
        'وصلتم إلى خمس وعشرين رسالة في يوم واحد!',
      );
      expect(ar.andMore(14), 'و14 أخرى');
    });
  });

  group('English', () {
    test('singular and plural, always digits', () {
      const expected = {
        0: '0 messages',
        1: '1 message',
        2: '2 messages',
        3: '3 messages',
        10: '10 messages',
        11: '11 messages',
        12: '12 messages',
        20: '20 messages',
        21: '21 messages',
        99: '99 messages',
        100: '100 messages',
        101: '101 messages',
      };
      expected.forEach((n, phrase) {
        expect(en.countCard(n, Counted.message), phrase);
        expect(en.countWords(n, Counted.message), phrase);
      });
      expect(en.countCard(12480, Counted.message), '12,480 messages');
      expect(en.countCard(1, Counted.day), '1 day');
      expect(en.countCard(47, Counted.day), '47 days');
    });

    test('"more than" sentences for both people', () {
      const tom = Person('Tom', Gender.he);
      const amy = Person('Amy', Gender.she);
      for (final n in [1, 2, 3, 10, 11, 12, 20, 21, 99, 100, 101]) {
        final unit = n == 1 ? 'message' : 'messages';
        expect(
          plain(en.moreMessages(tom, amy, n)),
          'Tom sent $n more $unit than Amy.',
        );
        expect(
          plain(en.moreMessages(amy, tom, n)),
          'Amy sent $n more $unit than Tom.',
        );
      }
      expect(
        plain(en.moreLaughs(amy, tom, 264)),
        'Amy laughed 264 more times than Tom.',
      );
      expect(
        plain(en.moreVoice(tom, amy, 1)),
        'Tom sent 1 more voice message than Amy.',
      );
      expect(
        plain(en.moreStarts(amy, tom, 61)),
        'Amy started the conversation 61 more times than Tom.',
      );
      expect(
        plain(en.moreWord(tom, amy, 34, 'good morning')),
        'Tom wrote “good morning” 34 more times than Amy.',
      );
      expect(
        plain(en.moreMedia(tom, amy, 106, CardVariant.typed)),
        'Tom sent photos and stickers 106 more times than Amy.',
      );
      expect(
        plain(en.moreMedia(tom, amy, 1, CardVariant.untyped)),
        'Tom sent media 1 more time than Amy.',
      );
      expect(
        plain(en.moreMedia(amy, tom, 660, CardVariant.instagram)),
        'Amy sent 660 more reels than Tom.',
      );
    });

    test('card text and dates', () {
      expect(en.periodLabel(Period.lastYear), 'Last year');
      expect(en.mediaHeadline(0, CardVariant.typed), '0 photos and stickers');
      expect(en.mediaHeadline(1, CardVariant.typed), '1 photo or sticker');
      expect(en.mediaHeadline(3, CardVariant.typed), '3 photos and stickers');
      expect(en.mediaHeadline(1, CardVariant.instagram), '1 reel');
      expect(en.mediaHeadline(1700, CardVariant.instagram), '1,700 reels');
      expect(en.mediaHeadline(1, CardVariant.untyped), '1 time');
      expect(en.and, '&');
      expect(en.percent(97), '97%');
      expect(en.stripShare(97), '97% within an hour');
      expect(en.replyDuration(0, underMinuteUnit), 'under a minute');
      expect(en.replyDuration(1, 'minute'), '1 minute');
      expect(en.replyDuration(3, 'day'), '3 days');
      const tom = Person('Tom', Gender.he);
      expect(
        en.usualReply(tom, 0, underMinuteUnit),
        'Usual reply while chatting: under a minute',
      );
      expect(
        en.usualReply(tom, 3, 'minute'),
        'Usual reply while chatting: 3 minutes',
      );
      expect(
        plain(en.longestWait(tom, 1, 'hour', '12 March')),
        'Longest wait before Tom replied: 1 hour, from 12 March',
      );
      expect(
        plain(en.replyByLongWaits(tom, 0, const Person('Amy', Gender.she), 14)),
        'Your shares are very close. Replies after more than 24 hours decide '
        'it: Tom 0, Amy 14.',
      );
      expect(
        en.replyTieSentence,
        'A tie: your shares of replies within an hour are very close.',
      );
      expect(
        en.replyNote,
        'We count the share of replies that came within an hour of the first '
        'message left without an answer. Starting a new conversation is not '
        'a reply.',
      );
      expect(en.silentValue(0, 365), 'None');
      expect(en.silentValue(3, 365), '3 only');
      expect(en.silentValue(120, 365), '120 days');
      expect(en.silentHeadline(3, 365), 'Only 3 days');
      expect(en.date('2026-02-14'), '14 February');
      expect(en.dateRange('2026-03-03', '2026-03-09', 7), '3–9 March (7 days)');
      expect(
        en.streakSentence(47, '2026-03-03', '2026-04-18'),
        'From 3 March to 18 April, without a single silent day.',
      );
      expect(
        plain(en.startsHeadline(const Person('Amy', Gender.she))),
        'Amy starts more',
      );
      expect(en.fastestHeadline(null), "It's a tie");
    });
  });

  test('names are wrapped in Unicode isolates', () {
    final s = ar.moreMessages(const Person('Omar', Gender.he), sara, 5);
    expect(s, contains('\u{2068}Omar\u{2069}'));
    expect(s, contains('\u{2068}سارة\u{2069}'));
  });

  test('the copy never says the app reads a chat', () {
    for (final p in [ar, en]) {
      final all = [
        p.replyNote,
        p.replyTieSentence,
        p.usualReply(ali, 3, 'minute'),
        p.longestWait(ali, 3, 'day', ''),
        p.replyByLongWaits(ali, 0, sara, 3),
        p.untypedMediaNote,
        p.noStarts,
        p.tieSentence,
      ].join(' ');
      expect(all, isNot(contains('نقرأ')));
      expect(all, isNot(contains('نطّلع')));
      expect(all.toLowerCase(), isNot(contains('read')));
    }
  });
}
