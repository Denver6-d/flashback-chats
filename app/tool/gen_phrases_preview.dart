// Writes docs/phrases-preview.md: every sentence the phrase builders can
// produce, in Arabic and English, for sample values, so the wording can be
// reviewed in one place.
//
// Run from the app folder:   dart run tool/gen_phrases_preview.dart
// A test (test/phrases/phrases_preview_test.dart) fails when the file in
// docs/ is out of date.
import 'dart:io';

import 'package:flashback/phrases/phrases.dart';

const previewPath = '../docs/phrases-preview.md';

/// The sample values the owner asked for.
const values = [0, 1, 2, 3, 11, 100, 101];

const ali = Person('علي', Gender.he);
const sara = Person('سارة', Gender.she);
const aliEn = Person('Ali', Gender.he);
const saraEn = Person('Sara', Gender.she);

String _plain(String s) => s.replaceAll(RegExp('[\u{2068}\u{2069}]'), '');

String _table(List<String> header, List<List<String>> rows) {
  final b = StringBuffer()
    ..writeln('| ${header.join(' | ')} |')
    ..writeln('|${List.filled(header.length, '---').join('|')}|');
  for (final row in rows) {
    b.writeln('| ${row.map(_plain).join(' | ')} |');
  }
  return b.toString();
}

/// One "who has more" sentence for each value, for he and for she.
/// Zero is not a "more" sentence: the sheet shows [none] (both have nothing)
/// or the tie sentence (equal, non-zero).
String _moreTable(
  Phrases p,
  Person he,
  Person she,
  String Function(Person leader, Person other, int diff) more,
  String none,
) {
  final arabic = p.languageCode == 'ar';
  return _table(
    arabic
        ? ['الفارق', 'هو (علي يتقدّم)', 'هي (سارة تتقدّم)']
        : ['Difference', 'He (Ali leads)', 'She (Sara leads)'],
    [
      for (final n in values)
        if (n == 0)
          ['0', none, p.tieSentence]
        else
          ['$n', more(he, she, n), more(she, he, n)],
    ],
  );
}

String buildPreview() {
  final ar = Phrases.of('ar');
  final en = Phrases.of('en');
  final b = StringBuffer();

  b.writeln('''
# Phrases preview — for copy review

**Generated file.** Do not edit it by hand: change the phrase builders in
`app/lib/phrases/` and run `dart run tool/gen_phrases_preview.dart` in `app/`.

Every sentence the app can generate for the result card and its bottom
sheets, in Arabic and English. Sample people: **علي** (هو) and **سارة** (هي);
in English **Ali** (he) and **Sara** (she). Sample values: ${values.join(', ')}.
Fixed screen texts (buttons, guides, errors) are not listed here: they are in
`app/lib/l10n/app_ar.arb` and `app_en.arb`.

## Rules the builders follow

- **On the card:** always Western digits. Exception: 1 and 2 use the Arabic
  forms that have no numeral («يوم واحد», «يومان»), and 0 is «ولا يوم».
- **In a sentence (Arabic):** numbers in words up to 100, digits above.
  Every sentence puts the number after «بفارق», «خلال» or «إلى», so the number
  is always in the same case.
- **Noun after digits:** by the last two digits: 3 to 10 take the plural
  («103 أيام»), 11 to 99 the singular with tanween («111 يومًا»), 00 to 02 the
  plain singular («200 يوم»).
- **He / she:** Arabic verbs agree with each person («أرسل / أرسلت»,
  «ضحك / ضحكت», «بدأ / بدأت», «يرد / ترد»). English verbs do not change.
- **Never** "we read / look at your chat": the app analyses and counts.

## Please check

1. The design sample writes «1,204 ضحكة». By the rule above the app writes
   «1,204 ضحكات» (a number ending in 04). Say if you prefer the singular after
   every large number.
2. «بفارق خمس وعشرين رسالة» is the "difference" wording used for every
   who-has-more sentence. It replaced a direct object («أرسل علي 25 رسالة
   أكثر»), which reads as "25 times more".
3. Media and reels are counted with «مرة» and «مقطع» in sentences («بفارق 106
   مرات», «بفارق 660 مقطعًا»), while the headline keeps «586 صورة وستيكر» and
   «1,700 ريلز» as designed.
4. Texts that are not in the designs: the tie and "nothing in this period"
   sentences, and «وصلتم إلى … في يوم واحد!» (the design has «612 رسالة في يوم
   واحد!»).
5. New on 2 Dec 2026, after the phone test:
   - a reply time under one minute reads «أقل من دقيقة»;
   - the photos-and-stickers headline follows the number rules: «ولا صورة
     ولا ستيكر», «صورة أو ستيكر واحد», «صورتان أو ستيكران», «3 صور
     وستيكرز», «11 صورة وستيكر». The forms for 0, 1 and 2 are new wording;
   - «ريلز» is treated as a word that does not change («3 ريلز», «11 ريلز»),
     with «ريلز واحد» and «مقطعا ريلز» for 1 and 2.
6. New on 3 Dec 2026, the share of replies within an hour:
   - the card strip is «97% خلال ساعة» / "97% within an hour" (your wording);
   - the two lines under each person's bar («وقت رده / ردها المعتاد أثناء
     المحادثة», «أطول انتظار قبل رد علي», which names the person who replied
     late), the note, the tie sentence and the sentence for close shares («…
     فحُسمت بعدد الردود بعد أكثر من 24 ساعة») are new wording;
   - 100% is shown only when every reply came within the hour, and 0% only
     when none did; anything between reads 1% to 99%;
   - the "no starts" sentence lost «لم يتوقف الكلام 6 ساعات كاملة»: it is no
     longer the rule.
''');

  // --- 1. counts -------------------------------------------------------------
  b.writeln('## 1. Counts\n');
  b.writeln('### Arabic, inside a sentence\n');
  b.writeln(
    _table(
      ['العدد', 'رسالة (مؤنث)', 'يوم (مذكر)', 'مرة', 'دقيقة', 'ساعة', 'مقطع'],
      [
        for (final n in [...values, 12, 20, 21, 25, 99]..sort())
          [
            '$n',
            ar.countWords(n, Counted.message),
            ar.countWords(n, Counted.day),
            ar.countWords(n, Counted.time),
            ar.countWords(n, Counted.minute),
            ar.countWords(n, Counted.hour),
            ar.countWords(n, Counted.clip),
          ],
      ],
    ),
  );
  b.writeln('### On the card and in sheet rows\n');
  b.writeln(
    _table(
      ['n', 'رسالة', 'يوم', 'مرة', 'ضحكة', 'رسالة صوتية', 'دقيقة', 'English'],
      [
        for (final n in [...values, 47, 1204, 12480])
          [
            '$n',
            ar.countCard(n, Counted.message),
            ar.countCard(n, Counted.day),
            ar.countCard(n, Counted.time),
            ar.countCard(n, Counted.laugh),
            ar.countCard(n, Counted.voiceMessage),
            ar.countCard(n, Counted.minute),
            '${en.countCard(n, Counted.message)} / '
                '${en.countCard(n, Counted.day)} / '
                '${en.countCard(n, Counted.time)}',
          ],
      ],
    ),
  );

  // --- 2. card labels ----------------------------------------------------------
  b.writeln('## 2. Card labels\n');
  b.writeln(
    _table(
      ['العربية', 'English'],
      [
        for (final period in Period.values)
          [ar.periodLabel(period), en.periodLabel(period)],
        for (final source in ChatSource.values)
          [ar.sourceLabel(source), en.sourceLabel(source)],
        for (final variant in CardVariant.values)
          [ar.mediaTileLabel(variant), en.mediaTileLabel(variant)],
        [ar.streakLabel, en.streakLabel],
        [ar.laughsLabel, en.laughsLabel],
        [ar.voiceLabel, en.voiceLabel],
        [ar.mostActiveDayLabel, en.mostActiveDayLabel],
        [
          '${ar.startsLabel(Gender.he)} / ${ar.startsLabel(Gender.she)} / '
              '${ar.startsLabel(null)}',
          '${en.startsLabel(Gender.he)} / ${en.startsLabel(null)}',
        ],
        [ar.silentLabel, en.silentLabel],
        [ar.quoted('صباح الخير'), en.quoted('good morning')],
        [ar.fastestLabel, en.fastestLabel],
        [ar.tie, en.tie],
        [ar.footer, en.footer],
        ['علي ${ar.and} سارة', 'Ali ${en.and} Sara'],
      ],
    ),
  );

  // --- 3. card values ------------------------------------------------------------
  b.writeln('## 3. Card values\n');
  b.writeln('### Longest streak, custom word, replies within an hour\n');
  b.writeln(
    _table(
      ['n', 'أطول سلسلة', 'الكلمة', 'الأسرع ردًا (نسبة)', 'English'],
      [
        for (final n in values)
          [
            '$n',
            ar.countCard(n, Counted.day),
            ar.countCard(n, Counted.time),
            n > 100 ? '—' : ar.stripShare(n),
            '${en.countCard(n, Counted.day)} / ${en.countCard(n, Counted.time)}'
                '${n > 100 ? '' : ' / ${en.stripShare(n)}'}',
          ],
      ],
    ),
  );
  b.writeln('### Days without messages (tile, then sheet headline)\n');
  b.writeln(
    _table(
      ['الأيام / النافذة', 'الخانة', 'عنوان التفاصيل', 'English'],
      [
        for (final (count, window) in const [
          (0, 365),
          (1, 365),
          (2, 365),
          (3, 365),
          (11, 365),
          (100, 365),
          (101, 2000),
          (3, 7),
        ])
          [
            '$count / $window',
            ar.silentValue(count, window),
            ar.silentHeadline(count, window),
            '${en.silentValue(count, window)} · '
                '${en.silentHeadline(count, window)}',
          ],
      ],
    ),
  );

  // --- 4. who has more -------------------------------------------------------------
  b.writeln('## 4. Sheet sentences: who has more\n');
  b.writeln(
    'For a difference of 0 the sheet shows the "nothing" sentence when '
    'both have none (first column) or the tie sentence when both have the '
    'same number (second column).\n',
  );

  final sections =
      <
        (
          String,
          String Function(Phrases, Person, Person, int),
          String Function(Phrases),
        )
      >[
        ('Messages', (p, l, o, n) => p.moreMessages(l, o, n), (p) => '—'),
        (
          'Photos and stickers (typed WhatsApp card)',
          (p, l, o, n) => p.moreMedia(l, o, n, CardVariant.typed),
          (p) => p.noMedia(CardVariant.typed),
        ),
        (
          'Media (untyped WhatsApp card)',
          (p, l, o, n) => p.moreMedia(l, o, n, CardVariant.untyped),
          (p) => p.noMedia(CardVariant.untyped),
        ),
        (
          'Reels (Instagram card)',
          (p, l, o, n) => p.moreMedia(l, o, n, CardVariant.instagram),
          (p) => p.noMedia(CardVariant.instagram),
        ),
        ('Laughs', (p, l, o, n) => p.moreLaughs(l, o, n), (p) => p.noLaughs),
        (
          'Voice messages',
          (p, l, o, n) => p.moreVoice(l, o, n),
          (p) => p.noVoice,
        ),
        (
          'Who starts the conversation',
          (p, l, o, n) => p.moreStarts(l, o, n),
          (p) => p.noStarts,
        ),
        (
          'Custom word',
          (p, l, o, n) => p.moreWord(
            l,
            o,
            n,
            p.languageCode == 'ar' ? 'صباح الخير' : 'good morning',
          ),
          (p) =>
              p.noWord(p.languageCode == 'ar' ? 'صباح الخير' : 'good morning'),
        ),
      ];
  for (final (title, more, none) in sections) {
    b.writeln('### $title\n');
    b.writeln(
      _moreTable(ar, ali, sara, (l, o, n) => more(ar, l, o, n), none(ar)),
    );
    b.writeln(
      _moreTable(en, aliEn, saraEn, (l, o, n) => more(en, l, o, n), none(en)),
    );
  }

  // --- 5. titles and headlines ---------------------------------------------------
  b.writeln('## 5. Sheet titles and headlines\n');
  b.writeln(
    _table(
      ['العربية', 'English'],
      [
        [ar.messagesTitle, en.messagesTitle],
        for (final variant in CardVariant.values)
          [ar.mediaTitle(variant), en.mediaTitle(variant)],
        [ar.streakTitle, en.streakTitle],
        [ar.laughsTitle, en.laughsTitle],
        [ar.voiceTitle, en.voiceTitle],
        [ar.mostActiveDayTitle, en.mostActiveDayTitle],
        [ar.startsTitle, en.startsTitle],
        [ar.silentTitle, en.silentTitle],
        [ar.wordTitle('صباح الخير'), en.wordTitle('good morning')],
        [ar.fastestTitle, en.fastestTitle],
      ],
    ),
  );
  b.writeln('### Headlines that name a person\n');
  b.writeln(
    _table(
      ['', 'هو', 'هي', 'تعادل', 'English'],
      [
        [
          'من يبدأ',
          ar.startsHeadline(ali),
          ar.startsHeadline(sara),
          ar.startsHeadline(null),
          '${en.startsHeadline(aliEn)} / ${en.startsHeadline(null)}',
        ],
        [
          'من يرد أسرع',
          ar.fastestHeadline(ali),
          ar.fastestHeadline(sara),
          ar.fastestHeadline(null),
          '${en.fastestHeadline(saraEn)} / ${en.fastestHeadline(null)}',
        ],
      ],
    ),
  );
  b.writeln('### Media headlines\n');
  b.writeln(
    _table(
      ['n', 'صور وستيكرز', 'وسائط', 'ريلز', 'English'],
      [
        for (final n in values)
          [
            '$n',
            ar.mediaHeadline(n, CardVariant.typed),
            ar.mediaHeadline(n, CardVariant.untyped),
            ar.mediaHeadline(n, CardVariant.instagram),
            '${en.mediaHeadline(n, CardVariant.typed)} / '
                '${en.mediaHeadline(n, CardVariant.untyped)} / '
                '${en.mediaHeadline(n, CardVariant.instagram)}',
          ],
      ],
    ),
  );

  // --- 6. other sentences --------------------------------------------------------------
  b.writeln('## 6. Other sheet sentences\n');
  b.writeln('### Replies: the lines under each person\'s bar\n');
  b.writeln(
    _table(
      ['', 'هو', 'هي', 'English'],
      [
        for (final (v, u) in const [
          (0, underMinuteUnit),
          (1, 'minute'),
          (2, 'minute'),
          (3, 'minute'),
          (11, 'minute'),
          (1, 'hour'),
          (3, 'hour'),
        ])
          [
            'usual: $v $u',
            ar.usualReply(ali, v, u),
            ar.usualReply(sara, v, u),
            en.usualReply(saraEn, v, u),
          ],
        for (final (v, u) in const [
          (0, underMinuteUnit),
          (2, 'minute'),
          (1, 'hour'),
          (25, 'hour'),
          (2, 'day'),
          (3, 'day'),
          (11, 'day'),
          (14, 'day'),
        ])
          [
            'longest: $v $u',
            ar.longestWait(ali, v, u, ar.date('2026-03-12')),
            ar.longestWait(sara, v, u, ar.date('2026-03-12', year: true)),
            en.longestWait(saraEn, v, u, en.date('2026-03-12')),
          ],
      ],
    ),
  );
  b.writeln('### Replies: close shares, decided by waits over 24 hours\n');
  b.writeln(
    _table(
      ['العربية', 'English'],
      [
        for (final (few, many) in const [(0, 1), (0, 14), (3, 101)])
          [
            ar.replyByLongWaits(sara, few, ali, many),
            en.replyByLongWaits(saraEn, few, aliEn, many),
          ],
      ],
    ),
  );
  b.writeln('### Most active day\n');
  b.writeln(
    _table(
      ['n', 'العربية', 'English'],
      [
        for (final n in [...values.where((n) => n > 0), 612])
          ['$n', ar.mostActiveDaySentence(n), en.mostActiveDaySentence(n)],
      ],
    ),
  );
  b.writeln('### Longest streak\n');
  b.writeln(
    _table(
      ['الأيام', 'العربية', 'English'],
      [
        [
          '47',
          ar.streakSentence(47, '2026-03-03', '2026-04-18'),
          en.streakSentence(47, '2026-03-03', '2026-04-18'),
        ],
        [
          '47 (chat longer than a year)',
          ar.streakSentence(47, '2025-12-20', '2026-02-04', year: true),
          en.streakSentence(47, '2025-12-20', '2026-02-04', year: true),
        ],
        [
          '1',
          ar.streakSentence(1, '2026-03-03', '2026-03-03'),
          en.streakSentence(1, '2026-03-03', '2026-03-03'),
        ],
      ],
    ),
  );
  b.writeln('### Fixed sentences\n');
  b.writeln(
    _table(
      ['العربية', 'English'],
      [
        [ar.tieSentence, en.tieSentence],
        [ar.replyTieSentence, en.replyTieSentence],
        [ar.noSilentDays, en.noSilentDays],
        [ar.replyNote, en.replyNote],
        [ar.untypedMediaNote, en.untypedMediaNote],
        [ar.andMore(12), en.andMore(12)],
      ],
    ),
  );

  // --- 7. dates ---------------------------------------------------------------------------
  b.writeln('## 7. Dates and ranges\n');
  b.writeln(
    _table(
      ['', 'العربية', 'English'],
      [
        ['Day', ar.date('2026-02-14'), en.date('2026-02-14')],
        [
          'Day with year',
          ar.date('2026-02-14', year: true),
          en.date('2026-02-14', year: true),
        ],
        [
          'One silent day',
          ar.dateRange('2026-06-12', '2026-06-12', 1),
          en.dateRange('2026-06-12', '2026-06-12', 1),
        ],
        [
          'Two days',
          ar.dateRange('2026-06-12', '2026-06-13', 2),
          en.dateRange('2026-06-12', '2026-06-13', 2),
        ],
        [
          'Range in one month',
          ar.dateRange('2026-03-03', '2026-03-09', 7),
          en.dateRange('2026-03-03', '2026-03-09', 7),
        ],
        [
          'Range across months',
          ar.dateRange('2026-02-20', '2026-03-02', 11),
          en.dateRange('2026-02-20', '2026-03-02', 11),
        ],
        [
          'Range across years',
          ar.dateRange('2025-12-30', '2026-01-02', 4, year: true),
          en.dateRange('2025-12-30', '2026-01-02', 4, year: true),
        ],
      ],
    ),
  );
  b.writeln(
    'All twelve months: '
    '${[for (var m = 1; m <= 12; m++) ar.date('2026-${'$m'.padLeft(2, '0')}-01').substring(2)].join('، ')}.',
  );

  return '${b.toString().trimRight()}\n';
}

void main() {
  File(previewPath).writeAsStringSync(buildPreview());
  stdout.writeln('wrote $previewPath');
}
