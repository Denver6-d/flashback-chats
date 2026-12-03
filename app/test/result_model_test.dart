// What the card and its bottom sheets say, checked as plain data.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sample_results.dart';

String plain(String s) => s.replaceAll(RegExp('[\u{2068}\u{2069}]'), '');

void main() {
  final ar = Phrases.of('ar');
  final en = Phrases.of('en');

  group('card content', () {
    test('typed WhatsApp card: the design sample', () {
      final c = buildCardData(sampleResult(), arabicPeople, ar);
      expect(c.periodLabel, 'آخر سنة');
      expect(c.sourceLabel, 'واتساب');
      expect([c.nameA, c.and, c.nameB], ['علي', 'و', 'سارة']);
      expect(c.total, 12480);
      expect(c.totalUnit, 'رسالة');
      expect(c.shareA, closeTo(0.52, 0.001));
      expect(c.mediaLabel, 'صور وستيكرز أرسلتموها لبعض');
      expect(c.media, 586);
      expect(c.footer, 'اصنع فلاش باك لمحادثتك');
      expect(c.dateRange, '3 ديسمبر 2025 – 2 ديسمبر 2026');

      expect(
        [for (final t in c.tiles) t.id],
        [
          TileId.streak,
          TileId.laughs,
          TileId.voice,
          TileId.starts,
          TileId.silent,
          TileId.word,
        ],
      );
      expect(
        [for (final t in c.tiles) t.label],
        [
          'أطول سلسلة',
          'ضحكات',
          'صوتيات',
          'تبدأ أكثر',
          'أيام الانقطاع',
          '«صباح الخير»',
        ],
      );
      expect(
        [for (final t in c.tiles) t.value.text],
        ['47 يومًا', '1,204', '312', 'سارة', '3 فقط', '88 مرة'],
      );
      expect(c.tiles[0].look, TileLook.lime);
      expect(c.tiles[3].valueColor, FbColors.personB);
      expect(c.tiles[4].valueColor, FbColors.lime);
      expect(c.tiles[5].look, TileLook.surface, reason: 'no violet border');
      expect(c.tiles[5].valueColor, FbColors.violetPale);

      final f = c.fastest!;
      expect(f.label, 'الأسرع ردًا');
      expect(f.name, 'سارة');
      expect(f.nameColor, FbColors.personB);
      expect(f.share, '97% خلال ساعة');

      expect(c.revealOrder, [
        TileId.messages,
        TileId.media,
        TileId.streak,
        TileId.laughs,
        TileId.voice,
        TileId.starts,
        TileId.silent,
        TileId.word,
        TileId.fastest,
      ]);
    });

    test('numbers count up as digits; the unit stays put', () {
      final c = buildCardData(sampleResult(), arabicPeople, ar);
      final streak = c.tiles[0].value;
      expect(streak.count, 47);
      expect([streak.prefix, streak.suffix], ['', ' يومًا']);
      expect(streak.isNumberOnly, isFalse);
      final laughs = c.tiles[1].value;
      expect(laughs.count, 1204);
      expect(laughs.isNumberOnly, isTrue);
      final silent = c.tiles[4].value;
      expect(silent.count, 3);
      expect(silent.suffix, ' فقط');
      expect(c.tiles[3].value.countsUp, isFalse, reason: 'a name');
    });

    test('untyped card: media shared and the most active day', () {
      final c = buildCardData(untypedSample(), arabicPeople, ar);
      expect(c.mediaLabel, 'وسائط أرسلتموها لبعض');
      expect(c.media, 898);
      expect(c.tiles[2].id, TileId.mostActiveDay);
      expect(c.tiles[2].label, 'أكثر يوم');
      expect(c.tiles[2].value.text, '14 فبراير');
      expect(c.tiles[2].valueSize, 16);
      expect(c.tiles.any((t) => t.id == TileId.voice), isFalse);
    });

    test('Instagram card: reels and its own badge', () {
      final c = buildCardData(instagramSample(), arabicPeople, ar);
      expect(c.sourceLabel, 'إنستغرام');
      expect(c.source, ChatSource.instagram);
      expect(c.mediaLabel, 'ريلز أرسلتموها لبعض');
      expect(c.media, 1700);
      expect(c.tiles[2].id, TileId.voice);
    });

    test(
      'the fastest-replier strip is absent when the stat is unavailable',
      () {
        final c = buildCardData(sampleResult(fastest: false), arabicPeople, ar);
        expect(c.fastest, isNull);
        expect(c.revealOrder, isNot(contains(TileId.fastest)));
        expect(c.revealOrder, hasLength(8));
      },
    );

    test('without a custom word there are five small tiles', () {
      final c = buildCardData(sampleResult(word: null), arabicPeople, ar);
      expect(c.tiles, hasLength(5));
      expect(c.tiles.any((t) => t.id == TileId.word), isFalse);
    });

    test('he / she on the "starts more" tile; ties', () {
      final he = buildCardData(
        sampleResult(starts: const [9, 4]),
        arabicPeople,
        ar,
      );
      expect(he.tiles[3].label, 'يبدأ أكثر');
      expect(he.tiles[3].value.text, 'علي');
      expect(he.tiles[3].valueColor, FbColors.personA);

      final tie = buildCardData(
        sampleResult(starts: const [5, 5], winner: null),
        arabicPeople,
        ar,
      );
      expect(tie.tiles[3].label, 'من يبدأ أكثر');
      expect(tie.tiles[3].value.text, 'تعادل');
      expect(tie.fastest!.name, 'تعادل');
      expect(
        tie.fastest!.share,
        '94% خلال ساعة',
        reason: 'on a tie: the share of both people\'s replies together',
      );
    });

    test(
      'small numbers use the forms without a numeral, and do not count up',
      () {
        final c = buildCardData(
          sampleResult(
            messages: const [2, 1],
            media: const [0, 0],
            voice: const [0, 0],
            laughs: const [0, 0],
            wordCounts: const [1, 1],
            streakDays: 1,
            streakStart: '2026-12-02',
            streakEnd: '2026-12-02',
            silent: const [],
          ),
          arabicPeople,
          ar,
        );
        expect(c.total, 3);
        expect(c.totalUnit, 'رسائل');
        expect(c.tiles[0].value.text, 'يوم واحد');
        expect(c.tiles[0].value.countsUp, isFalse);
        expect(c.tiles[1].value.text, '0');
        expect(c.tiles[4].value.text, 'ولا يوم');
        expect(c.tiles[4].valueColor, FbColors.lime);
        expect(c.tiles[5].value.text, 'مرتان');
      },
    );

    test('many silent days are not "only"', () {
      final c = buildCardData(
        sampleResult(
          silent: const [SilentRange('2026-01-01', '2026-04-30', 120)],
        ),
        arabicPeople,
        ar,
      );
      expect(c.tiles[4].value.text, '120 يومًا');
      expect(c.tiles[4].valueColor, FbColors.text);
    });

    test('the period label follows the effective period', () {
      final c = buildCardData(
        sampleResult(
          period: Period.wholeChat,
          start: '2026-03-01',
          end: '2026-03-12',
          days: 12,
        ),
        arabicPeople,
        ar,
      );
      expect(c.periodLabel, 'كل المحادثة');
      expect(c.dateRange, '1 مارس – 12 مارس 2026');
    });

    test('English card', () {
      final c = buildCardData(
        sampleResult(word: 'good morning'),
        englishPeople,
        en,
      );
      expect(c.periodLabel, 'Last year');
      expect(c.sourceLabel, 'WhatsApp');
      expect(c.and, '&');
      expect(c.totalUnit, 'messages');
      expect(
        [for (final t in c.tiles) t.value.text],
        ['47 days', '1,204', '312', 'Sara', '3 only', '88 times'],
      );
      expect(c.tiles[5].label, '“good morning”');
      expect(c.fastest!.share, '97% within an hour');
      expect(c.dateRange, '3 Dec 2025 – 2 Dec 2026');
    });
  });

  group('bottom sheets', () {
    SheetContent sheet(TileId tile, [AnalysisResult? r]) =>
        buildSheet(tile, r ?? sampleResult(), arabicPeople, ar);

    test('messages', () {
      final s = sheet(TileId.messages);
      expect(s.title, 'الرسائل');
      expect(s.headline, '12,480 رسالة');
      expect([for (final r in s.rows) r.name], ['علي', 'سارة']);
      expect([for (final r in s.rows) r.value], ['6,490', '5,990']);
      expect(s.rows[0].fraction, closeTo(0.52, 0.001));
      expect(s.rows[1].fraction, closeTo(0.48, 0.001));
      expect(
        [for (final r in s.rows) r.color],
        [FbColors.personA, FbColors.personB],
      );
      expect(s.notes.map(plain), [
        'أرسل علي رسائل أكثر من سارة، بفارق 500 رسالة.',
      ]);
    });

    test('photos and stickers, media, reels', () {
      final typed = sheet(TileId.media);
      expect(typed.title, 'الصور والستيكرز');
      expect(typed.headline, '586 صورة وستيكر');
      expect([for (final r in typed.rows) r.value], ['240', '346']);
      expect(typed.notes.map(plain), [
        'أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق 106 مرات.',
      ]);

      final untyped = sheet(TileId.media, untypedSample());
      expect(untyped.title, 'الوسائط');
      expect(untyped.headline, '898 مرة');
      expect(untyped.notes, hasLength(2));
      expect(
        plain(untyped.notes[0]),
        'أرسلت سارة وسائط أكثر من علي، بفارق 138 مرة.',
      );
      expect(untyped.notes[1], ar.untypedMediaNote);

      final reels = sheet(TileId.media, instagramSample());
      expect(reels.title, 'الريلز');
      expect(reels.headline, '1,700 ريلز');
      expect(
        plain(reels.notes.single),
        'أرسلت سارة ريلز أكثر من علي، بفارق 660 مقطعًا.',
      );
    });

    test('streak: dates, no per-person rows', () {
      final s = sheet(TileId.streak);
      expect(s.title, 'أطول سلسلة يومية');
      expect(s.headline, '47 يومًا');
      expect(s.rows, isEmpty);
      expect(s.notes, ['من 3 مارس إلى 18 أبريل، بلا يوم واحد من الصمت.']);
    });

    test('laughs and voice messages', () {
      final laughs = sheet(TileId.laughs);
      expect(laughs.title, 'الضحكات');
      expect(laughs.headline, '1,204 ضحكات');
      expect(
        plain(laughs.notes.single),
        'ضحكت سارة أكثر من علي، بفارق 264 مرة.',
      );
      final voice = sheet(TileId.voice);
      expect(voice.title, 'الرسائل الصوتية');
      expect(voice.headline, '312 رسالة صوتية');
      expect(
        plain(voice.notes.single),
        'أرسل علي رسائل صوتية أكثر من سارة، بفارق تسعين رسالة.',
      );
    });

    test('most active day', () {
      final s = sheet(TileId.mostActiveDay, untypedSample());
      expect(s.title, 'أكثر يوم نشاطًا');
      expect(s.headline, '14 فبراير');
      expect([for (final r in s.rows) r.value], ['290', '322']);
      expect(s.rows[0].fraction, closeTo(290 / 612, 0.0001));
      expect(s.notes, ['وصلتم إلى 612 رسالة في يوم واحد!']);
    });

    test('who starts', () {
      final s = sheet(TileId.starts);
      expect(s.title, 'من يبدأ المحادثة');
      expect(plain(s.headline), 'سارة تبدأ أكثر');
      expect([for (final r in s.rows) r.value], ['140 مرة', '201 مرة']);
      expect(s.rows[1].fraction, closeTo(201 / 341, 0.0001));
      expect(
        plain(s.notes.single),
        'بدأت سارة المحادثة أكثر من علي، بفارق إحدى وستين مرة.',
      );
    });

    test('silent days: a list of dates and ranges', () {
      final s = sheet(TileId.silent);
      expect(s.title, 'أيام الانقطاع');
      expect(s.headline, '3 أيام فقط');
      expect(s.rows, isEmpty);
      expect(s.notes, ['12 يونيو، 2 أغسطس، 19 أكتوبر']);

      final ranges = sheet(
        TileId.silent,
        sampleResult(
          silent: const [
            SilentRange('2026-03-03', '2026-03-09', 7),
            SilentRange('2026-06-12', '2026-06-12', 1),
          ],
        ),
      );
      expect(ranges.headline, '8 أيام فقط');
      expect(ranges.notes, ['3–9 مارس (7 أيام)، 12 يونيو']);

      final none = sheet(TileId.silent, sampleResult(silent: const []));
      expect(none.headline, 'ولا يوم واحد');
      expect(none.notes, ['لم يمرّ يوم واحد بلا رسائل.']);
    });

    test('a long list of silent ranges is cut, with a count of the rest', () {
      final many = [
        for (var m = 1; m <= 12; m++) ...[
          SilentRange(
            '2026-${'$m'.padLeft(2, '0')}-03',
            '2026-${'$m'.padLeft(2, '0')}-03',
            1,
          ),
          SilentRange(
            '2026-${'$m'.padLeft(2, '0')}-20',
            '2026-${'$m'.padLeft(2, '0')}-20',
            1,
          ),
        ],
      ];
      final s = sheet(TileId.silent, sampleResult(silent: many));
      final note = s.notes.single;
      expect('،'.allMatches(note).length, maxListedSilentRanges);
      expect(note, endsWith('و12 أخرى'));
    });

    test('custom word', () {
      final s = sheet(TileId.word);
      expect(s.title, 'كلمتكم «صباح الخير»');
      expect(s.headline, '88 مرة');
      expect([for (final r in s.rows) r.value], ['61', '27']);
      expect(
        plain(s.notes.single),
        'كتب علي «صباح الخير» أكثر من سارة، بفارق أربع وثلاثين مرة.',
      );
    });

    test('fastest replier: a bar of each share, usual time, longest wait', () {
      final s = sheet(TileId.fastest);
      expect(s.title, 'من يرد أسرع');
      expect(plain(s.headline), 'سارة ترد أسرع');
      expect([for (final r in s.rows) r.name], ['علي', 'سارة']);
      expect([for (final r in s.rows) r.value], ['91%', '97%']);
      expect(s.rows[0].fraction, closeTo(0.91, 1e-9));
      expect(s.rows[1].fraction, closeTo(0.97, 1e-9));
      expect(s.rows[0].details.map(plain), [
        'وقت رده المعتاد أثناء المحادثة: 8 دقائق',
        'أطول انتظار قبل رد علي: 3 أيام، بدأ في 12 مارس',
      ]);
      expect(s.rows[1].details.map(plain), [
        'وقت ردها المعتاد أثناء المحادثة: 3 دقائق',
        'أطول انتظار قبل رد سارة: 9 ساعات، بدأ في 1 يوليو',
      ]);
      expect(s.notes, [ar.replyNote]);
    });

    test('fastest replier: the bar is the exact share, empty at zero', () {
      final s = sheet(
        TileId.fastest,
        sampleResult(withinHour: const [0, 400], winner: 1),
      );
      expect([for (final r in s.rows) r.value], ['0%', '100%']);
      expect([for (final r in s.rows) r.fraction], [0, 1]);
    });

    test('fastest replier: a tie shows the shared percentage', () {
      final r = sampleResult(withinHour: const [384, 388], winner: null);
      final c = buildCardData(r, arabicPeople, ar);
      expect(c.fastest!.name, 'تعادل');
      expect(c.fastest!.nameColor, FbColors.text);
      expect(c.fastest!.share, '97% خلال ساعة', reason: '772 of 800');
      final s = sheet(TileId.fastest, r);
      expect(s.headline, 'تعادل');
      expect([for (final row in s.rows) row.value], ['96%', '97%']);
      expect(s.notes, [ar.replyTieSentence, ar.replyNote]);

      final e = buildSheet(TileId.fastest, r, englishPeople, en);
      expect(e.headline, "It's a tie");
      expect(e.notes, [en.replyTieSentence, en.replyNote]);
      final ec = buildCardData(r, englishPeople, en);
      expect(ec.fastest!.name, 'Tie');
      expect(ec.fastest!.share, '97% within an hour');
    });

    test('fastest replier: close shares decided by waits over 24 hours', () {
      final r = sampleResult(
        withinHour: const [388, 384],
        overDay: const [14, 0],
        winner: 1,
        byLongWaits: true,
      );
      final c = buildCardData(r, arabicPeople, ar);
      expect(c.fastest!.name, 'سارة');
      expect(c.fastest!.share, '96% خلال ساعة', reason: "the winner's own");
      final s = sheet(TileId.fastest, r);
      expect([for (final row in s.rows) row.value], ['97%', '96%']);
      expect(plain(s.headline), 'سارة ترد أسرع');
      expect(s.notes.map(plain), [
        'النسبتان متقاربتان جدًا، فحُسمت بعدد الردود بعد أكثر من 24 ساعة: '
            'سارة 0، علي 14.',
        ar.replyNote,
      ]);
      final e = buildSheet(TileId.fastest, r, englishPeople, en);
      expect(
        plain(e.notes.first),
        'Your shares are very close. Replies after more than 24 hours decide '
        'it: Sara 0, Ali 14.',
      );
    });

    test('fastest replier: under a minute is never "1 minute"', () {
      final r = sampleResult(
        usual: const [WithinTime(0, underMinuteUnit), WithinTime(1, 'minute')],
        longest: const [WithinTime(0, underMinuteUnit), WithinTime(47, 'hour')],
      );
      final s = sheet(TileId.fastest, r);
      expect(s.rows[0].details.map(plain), [
        'وقت رده المعتاد أثناء المحادثة: أقل من دقيقة',
        'أطول انتظار قبل رد علي: أقل من دقيقة، بدأ في 12 مارس',
      ]);
      expect(s.rows[1].details[0], endsWith('دقيقة واحدة'));
      final e = buildSheet(TileId.fastest, r, englishPeople, en);
      expect(e.rows[0].details.map(plain), [
        'Usual reply while chatting: under a minute',
        'Longest wait before Ali replied: under a minute, from 12 March',
      ]);
      expect(e.rows[1].details.map(plain), [
        'Usual reply while chatting: 1 minute',
        'Longest wait before Sara replied: 47 hours, from 1 July',
      ]);
    });

    test('fastest replier: the year of a wait, when it is needed', () {
      // A wait that began before a window of a whole year: the day and month
      // alone would be read as the end of the window.
      final before = sheet(
        TileId.fastest,
        sampleResult(longestFrom: const ['2025-11-28', '2026-11-28']),
      );
      expect(before.rows[0].details[1], endsWith('بدأ في 28 نوفمبر 2025'));
      expect(before.rows[1].details[1], endsWith('بدأ في 28 نوفمبر'));

      final long = sheet(
        TileId.fastest,
        sampleResult(
          period: Period.wholeChat,
          start: '2024-01-10',
          end: '2026-12-02',
          days: 1058,
        ),
      );
      expect(long.rows[0].details[1], endsWith('بدأ في 12 مارس 2026'));
    });

    test('fastest replier: no usual time when every wait was long', () async {
      // Sara always takes two days; Omar answers in a minute.
      final b = StringBuffer();
      for (var d = 1; d <= 23; d += 2) {
        b
          ..writeln('3/$d/26, 9:00 am - Sara Test: good morning')
          ..writeln('3/$d/26, 9:01 am - Omar Test: morning, coffee?');
      }
      final session = AnalysisSession();
      await session.inspect(
        MemoryByteSource(Uint8List.fromList(utf8.encode(b.toString()))),
      );
      final r = await session.analyze(period: Period.wholeChat);
      const people = [Person('Sara', Gender.she), Person('Omar', Gender.he)];
      expect(r.fastestReplier.winner, 1);
      final s = buildSheet(TileId.fastest, r, people, en);
      expect([for (final row in s.rows) row.value], ['0%', '100%']);
      expect(s.rows[0].details.map(plain), [
        'Longest wait before Sara replied: 2 days, from 21 March',
      ]);
      expect(s.rows[1].details.map(plain), [
        'Usual reply while chatting: 1 minute',
        'Longest wait before Omar replied: 1 minute, from 23 March',
      ]);
    });

    // The owner's chat (3 Dec 2026): both reply within minutes while chatting,
    // but one person sometimes leaves a question for days. The old rule called
    // them equally fast.
    test(
      'owner case end to end: an Android chat with minute timestamps',
      () async {
        final b = StringBuffer();
        var now = DateTime.utc(2026, 1, 5, 10);
        void say(String who, Duration after, [String text = 'hello there']) {
          now = now.add(after);
          final h = now.hour % 12 == 0 ? 12 : now.hour % 12;
          final m = '${now.minute}'.padLeft(2, '0');
          final half = now.hour < 12 ? 'am' : 'pm';
          b.writeln(
            '${now.month}/${now.day}/26, $h:$m $half - $who Test: $text',
          );
        }

        say('Sara', Duration.zero);
        for (var episode = 0; episode < 14; episode++) {
          for (var i = 0; i < 6; i++) {
            say('Omar', const Duration(minutes: 2));
            say(
              'Sara',
              const Duration(minutes: 2),
              i == 5 ? 'وينك؟' : 'hello there',
            );
          }
          say('Omar', Duration(days: 1 + episode % 3));
          say('Sara', const Duration(minutes: 2));
        }
        final session = AnalysisSession();
        await session.inspect(
          MemoryByteSource(Uint8List.fromList(utf8.encode(b.toString()))),
        );
        final r = await session.analyze(period: Period.wholeChat);
        const people = [Person('سارة', Gender.she), Person('عمر', Gender.he)];
        final c = buildCardData(r, people, ar);
        expect(c.fastest!.name, 'سارة', reason: 'the other person wins');
        expect(c.fastest!.share, '100% خلال ساعة');
        final s = buildSheet(TileId.fastest, r, people, ar);
        expect(plain(s.headline), 'سارة ترد أسرع');
        expect([for (final row in s.rows) row.value], ['100%', '86%']);
        expect(s.rows[1].details.map(plain), [
          'وقت رده المعتاد أثناء المحادثة: دقيقتان',
          'أطول انتظار قبل رد عمر: 3 أيام، بدأ في 26 يناير',
        ]);
        // The wait names him, who replied late, and not her.
        expect(
          plain(s.rows[0].details[1]),
          startsWith('أطول انتظار قبل رد سارة: دقيقتان'),
        );
        // His late replies are not conversation starts.
        expect(r.conversationStarts.perSender, [1, 0]);
      },
    );

    for (final source in ChatSource.values) {
      test('fastest replier: the same strip and sheet on ${source.name}', () {
        final r = sampleResult(
          source: source,
          variant: source == ChatSource.instagram
              ? CardVariant.instagram
              : CardVariant.typed,
          withinHour: const [392, 300],
          winner: 0,
        );
        final c = buildCardData(r, arabicPeople, ar);
        expect(c.fastest!.name, 'علي');
        expect(c.fastest!.nameColor, FbColors.personA);
        expect(c.fastest!.share, '98% خلال ساعة');
        final s = sheet(TileId.fastest, r);
        expect(plain(s.headline), 'علي يرد أسرع');
        expect([for (final row in s.rows) row.value], ['98%', '75%']);
        expect([for (final row in s.rows) row.fraction], [0.98, 0.75]);
      });
    }

    test('ties and empty stats get their own sentence', () {
      final tie = sheet(TileId.laughs, sampleResult(laughs: const [7, 7]));
      expect(tie.notes, ['تعادل تام: العدد نفسه لكل منكما.']);
      expect([for (final r in tie.rows) r.fraction], [0.5, 0.5]);

      final none = sampleResult(
        media: const [0, 0],
        voice: const [0, 0],
        laughs: const [0, 0],
        wordCounts: const [0, 0],
        starts: const [0, 0],
      );
      expect(sheet(TileId.laughs, none).notes, ['لا ضحكات في هذه الفترة.']);
      expect(sheet(TileId.laughs, none).headline, 'ولا ضحكة');
      expect(sheet(TileId.voice, none).notes, [
        'لا رسائل صوتية في هذه الفترة.',
      ]);
      expect(sheet(TileId.media, none).notes, [
        'لا صور ولا ستيكرز في هذه الفترة.',
      ]);
      expect(sheet(TileId.word, none).notes, [
        'لم يكتب أحد «صباح الخير» في هذه الفترة.',
      ]);
      expect(sheet(TileId.starts, none).notes, [ar.noStarts]);
      expect(
        [for (final r in sheet(TileId.laughs, none).rows) r.fraction],
        [0, 0],
      );
    });

    test('dates carry the year only when the window is longer than a year', () {
      final long = sampleResult(
        period: Period.wholeChat,
        start: '2024-01-10',
        end: '2026-12-02',
        days: 1058,
      );
      expect(sheet(TileId.streak, long).notes, [
        'من 3 مارس 2026 إلى 18 أبريل 2026، بلا يوم واحد من الصمت.',
      ]);
      expect(sheet(TileId.silent, long).notes, [
        '12 يونيو 2026، 2 أغسطس 2026، 19 أكتوبر 2026',
      ]);
      expect(sheet(TileId.mostActiveDay, long).headline, '14 فبراير 2026');
      // The tile itself stays short.
      final card = buildCardData(
        sampleResult(
          variant: CardVariant.untyped,
          period: Period.wholeChat,
          start: '2024-01-10',
          end: '2026-12-02',
          days: 1058,
        ),
        arabicPeople,
        ar,
      );
      expect(card.tiles[2].value.text, '14 فبراير');
      expect(card.dateRange, '10 يناير 2024 – 2 ديسمبر 2026');
    });

    test('English sheets', () {
      SheetContent e(TileId tile) => buildSheet(
        tile,
        sampleResult(word: 'good morning'),
        englishPeople,
        en,
      );
      expect(e(TileId.messages).headline, '12,480 messages');
      expect(
        plain(e(TileId.messages).notes.single),
        'Ali sent 500 more messages than Sara.',
      );
      expect(plain(e(TileId.starts).headline), 'Sara starts more');
      expect(
        [for (final r in e(TileId.starts).rows) r.value],
        ['140 times', '201 times'],
      );
      expect(e(TileId.silent).notes, ['12 June, 2 August, 19 October']);
      expect([for (final r in e(TileId.fastest).rows) r.value], ['91%', '97%']);
      expect(e(TileId.fastest).rows[0].details.map(plain), [
        'Usual reply while chatting: 8 minutes',
        'Longest wait before Ali replied: 3 days, from 12 March',
      ]);
      expect(e(TileId.fastest).notes, [en.replyNote]);
      expect(e(TileId.word).title, 'Your word “good morning”');
    });

    test('every tile of every card has a sheet in both languages', () {
      for (final result in [
        sampleResult(),
        untypedSample(),
        instagramSample(),
        sampleResult(fastest: false, word: null),
      ]) {
        for (final (people, p) in [(arabicPeople, ar), (englishPeople, en)]) {
          final card = buildCardData(result, people, p);
          for (final tile in card.revealOrder) {
            final s = buildSheet(tile, result, people, p);
            expect(s.title, isNotEmpty, reason: tile.name);
            expect(s.headline, isNotEmpty, reason: tile.name);
            expect(s.notes, isNotEmpty, reason: tile.name);
            for (final note in s.notes) {
              expect(note, isNotEmpty, reason: tile.name);
            }
          }
        }
      }
    });
  });
}
