// Hand-built timelines with known answers for every stat
// (docs/plan.md, section 8). Sender 0 is "A", sender 1 is "B".
import 'dart:convert';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';
import '../support/timeline.dart';

const _photo = MessageKind.photo;
const _sticker = MessageKind.sticker;
const _voice = MessageKind.voice;
const _video = MessageKind.video;
const _unknown = MessageKind.mediaUnknown;

void main() {
  group('period window', () {
    Timeline quarter() => Timeline()
      ..add('2026-01-01 10:00', 0)
      ..add('2026-02-15 10:00', 1)
      ..add('2026-03-25 10:00', 0)
      ..add('2026-03-31 12:00', 1);

    test('rolling windows end on the last message in the export', () {
      final week = quarter().run(Period.lastWeek);
      expect([week.startDate, week.endDate], ['2026-03-25', '2026-03-31']);
      expect(week.days, 7);
      expect(week.effectivePeriod, Period.lastWeek);
      expect(week.totalMessages.total, 2);

      final month = quarter().run(Period.lastMonth);
      expect([month.startDate, month.endDate], ['2026-03-02', '2026-03-31']);
      expect(month.days, 30);
      expect(month.effectivePeriod, Period.lastMonth);
      expect(month.totalMessages.total, 2);
    });

    test('a window longer than the chat is clamped and becomes "whole chat"',
        () {
      final year = quarter().run(Period.lastYear);
      expect(year.requestedPeriod, Period.lastYear);
      expect(year.effectivePeriod, Period.wholeChat);
      expect([year.startDate, year.endDate], ['2026-01-01', '2026-03-31']);
      expect(year.days, 90);
      expect(year.totalMessages.total, 4);

      final whole = quarter().run(Period.wholeChat);
      expect(whole.toJson(), year.toJson()..['requestedPeriod'] = 'wholeChat');
    });

    test('a chat exactly as long as the window is the whole chat', () {
      final seven = Timeline()
        ..add('2026-03-25 10:00', 0)
        ..add('2026-03-31 10:00', 1);
      final r = seven.run(Period.lastWeek);
      expect(r.effectivePeriod, Period.wholeChat);
      expect(r.days, 7);
      expect(r.totalMessages.total, 2);

      final eight = Timeline()
        ..add('2026-03-24 10:00', 0)
        ..add('2026-03-31 10:00', 1);
      final q = eight.run(Period.lastWeek);
      expect(q.effectivePeriod, Period.lastWeek);
      expect(q.startDate, '2026-03-25');
      expect(q.totalMessages.total, 1);
    });

    test('window edges are calendar days, to the second', () {
      final t = Timeline()
        ..add('2026-03-01 08:00', 0)
        ..add('2026-03-24 23:59:59', 1) // one second before the window
        ..add('2026-03-25 00:00:00', 0) // first second of the window
        ..add('2026-03-31 23:59:59', 1); // last second of the anchor day
      final r = t.run(Period.lastWeek);
      expect(r.totalMessages.perSender, [1, 1]);
      expect(r.totalMessages.total, 2);
    });

    test('the anchor is the last COUNTABLE message', () {
      final t = Timeline()
        ..add('2026-03-01 08:00', 0)
        ..add('2026-03-20 08:00', 1)
        ..add('2026-03-30 08:00', 0, kind: MessageKind.call);
      final r = t.run(Period.lastWeek);
      expect(r.endDate, '2026-03-20');
      expect(r.startDate, '2026-03-14');
    });
  });

  group('totals', () {
    test('system lines, calls, deleted and blank rows are not counted', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-01 10:01', 1)
        ..add('2026-03-01 10:02', 0, kind: MessageKind.call)
        ..add('2026-03-01 10:03', 1, kind: MessageKind.deleted)
        ..add('2026-03-01 10:04', 0, kind: MessageKind.blank)
        ..add('2026-03-01 10:05', 1, kind: MessageKind.system)
        ..add('2026-03-01 10:06', 0, kind: _photo)
        ..add('2026-03-01 10:07', 0, kind: MessageKind.location)
        ..add('2026-03-01 10:08', 1, kind: MessageKind.contact);
      final r = t.run(Period.wholeChat);
      expect(r.totalMessages.total, 5);
      expect(r.totalMessages.perSender, [3, 2]);
      expect(r.totalMessages.available, isTrue);
      expect(r.mediaShared.total, 1,
          reason: 'location and contact are not media');
    });

    test('a chat with nothing countable is an empty chat', () {
      final t = Timeline()
        ..add('2026-03-01 10:02', 0, kind: MessageKind.call)
        ..add('2026-03-01 10:03', 1, kind: MessageKind.deleted);
      expect(() => t.run(Period.wholeChat),
          throwsFlashback(FlashbackErrorCode.emptyChat));
    });
  });

  group('media tiles and the adaptive card', () {
    Timeline media(Map<MessageKind, List<int>> perKind) {
      final t = Timeline()..add('2026-03-01 09:00', 0)..add('2026-03-01 09:01', 1);
      var minute = 10;
      perKind.forEach((kind, counts) {
        for (var s = 0; s < 2; s++) {
          for (var i = 0; i < counts[s]; i++) {
            t.add('2026-03-01 10:${minute++}', s, kind: kind);
          }
        }
      });
      return t;
    }

    test('exactly 90 % typed: the typed card', () {
      final r = media({
        _photo: [5, 0],
        _sticker: [0, 2],
        _voice: [1, 0],
        _video: [0, 1],
        _unknown: [1, 0],
      }).run(Period.wholeChat);
      expect(r.cardVariant, CardVariant.typed);
      expect(r.photosAndStickers.available, isTrue);
      expect(r.photosAndStickers.total, 7);
      expect(r.photosAndStickers.perSender, [5, 2]);
      expect(r.voice.available, isTrue);
      expect(r.voice.perSender, [1, 0]);
      expect(r.mediaShared.total, 10);
      expect(r.mediaShared.perSender, [7, 3]);
      expect(r.reels.available, isFalse);
    });

    test('just under 90 % (8 of 9): the untyped card', () {
      final r = media({
        _photo: [4, 2],
        _voice: [1, 1],
        _unknown: [0, 1],
      }).run(Period.wholeChat);
      expect(r.cardVariant, CardVariant.untyped);
      expect(r.photosAndStickers.available, isFalse);
      expect(r.voice.available, isFalse);
      expect(r.mediaShared.available, isTrue);
      expect(r.mediaShared.total, 9, reason: 'all media, including untyped');
      expect(r.mediaShared.perSender, [5, 4]);
    });

    test('just over 90 % (10 of 11): the typed card', () {
      final r = media({
        _photo: [6, 4],
        _unknown: [1, 0],
      }).run(Period.wholeChat);
      expect(r.cardVariant, CardVariant.typed);
    });

    test('the rule itself at 89 / 90 / 91 %', () {
      CardVariant v(int media, int untyped) =>
          whatsAppCardVariant(mediaMessages: media, untypedMedia: untyped);
      expect(v(100, 11), CardVariant.untyped);
      expect(v(100, 10), CardVariant.typed);
      expect(v(100, 9), CardVariant.typed);
      expect(v(0, 0), CardVariant.typed);
      expect(v(1, 1), CardVariant.untyped);
      expect(v(1, 0), CardVariant.typed);
    });

    test('no media at all: the typed card with truthful zeros', () {
      final r = media({}).run(Period.wholeChat);
      expect(r.cardVariant, CardVariant.typed);
      expect(r.photosAndStickers.total, 0);
      expect(r.photosAndStickers.available, isTrue);
      expect(r.voice.total, 0);
    });

    test('nothing typed: the untyped card', () {
      final r = media({
        _unknown: [3, 2],
      }).run(Period.wholeChat);
      expect(r.cardVariant, CardVariant.untyped);
      expect(r.mediaShared.perSender, [3, 2]);
    });

    test('the variant is decided per window', () {
      final t = Timeline();
      for (var i = 0; i < 5; i++) {
        t.add('2026-01-0${i + 1} 10:00', i.isEven ? 0 : 1, kind: _unknown);
      }
      t
        ..add('2026-03-30 10:00', 0, kind: _photo)
        ..add('2026-03-31 10:00', 1, kind: _sticker);
      expect(t.run(Period.lastWeek).cardVariant, CardVariant.typed);
      expect(t.run(Period.wholeChat).cardVariant, CardVariant.untyped);
    });

    test('Instagram: reels tile, no photos + stickers tile', () {
      final t = Timeline(source: ChatSource.instagram)
        ..add('2026-03-01 10:00', 0, kind: MessageKind.reel)
        ..add('2026-03-01 10:01', 1, kind: MessageKind.reel)
        ..add('2026-03-01 10:02', 1, kind: MessageKind.reel)
        ..add('2026-03-01 10:03', 0, kind: MessageKind.postShare)
        ..add('2026-03-01 10:04', 0, kind: _voice);
      final r = t.run(Period.wholeChat);
      expect(r.cardVariant, CardVariant.instagram);
      expect(r.reels.available, isTrue);
      expect(r.reels.perSender, [1, 2]);
      expect(r.photosAndStickers.available, isFalse);
      expect(r.voice.available, isTrue);
      expect(r.voice.total, 1);
    });
  });

  group('laughs and the custom word', () {
    test('a message counts once; only the window is counted', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0, laugh: true, hits: 4)
        ..add('2026-03-28 10:00', 0, laugh: true, hits: 2)
        ..add('2026-03-28 10:01', 1, laugh: true)
        ..add('2026-03-29 10:00', 1, hits: 3)
        ..add('2026-03-31 10:00', 0, kind: _photo, laugh: true, hits: 1);
      final week = t.run(Period.lastWeek, word: 'حبيبي');
      expect(week.laughs.total, 3);
      expect(week.laughs.perSender, [2, 1]);
      expect(week.customWord.available, isTrue);
      expect(week.customWord.word, 'حبيبي');
      expect(week.customWord.total, 6);
      expect(week.customWord.perSender, [3, 3]);

      final whole = t.run(Period.wholeChat, word: 'حبيبي');
      expect(whole.laughs.perSender, [3, 1]);
      expect(whole.customWord.perSender, [7, 3]);
    });

    test('no word chosen: the stat is unavailable', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0, hits: 4)
        ..add('2026-03-01 10:01', 1);
      final r = t.run(Period.wholeChat);
      expect(r.customWord.available, isFalse);
      expect(r.customWord.word, isNull);
      expect(r.customWord.total, 0);
    });
  });

  group('longest streak', () {
    test('a day counts if either person wrote; ties go to the most recent', () {
      final t = Timeline();
      for (final d in ['01', '02', '03', '05', '06', '07', '09']) {
        t.add('2026-03-$d 12:00', d == '02' || d == '06' ? 1 : 0);
      }
      final r = t.run(Period.wholeChat);
      expect(r.streak.days, 3);
      expect([r.streak.startDate, r.streak.endDate],
          ['2026-03-05', '2026-03-07']);
    });

    test('midnight splits days: 23:59 and 00:01 are two days', () {
      final t = Timeline()
        ..add('2026-03-10 23:59', 0)
        ..add('2026-03-11 00:01', 1);
      final r = t.run(Period.wholeChat);
      expect(r.streak.days, 2);
      expect([r.streak.startDate, r.streak.endDate],
          ['2026-03-10', '2026-03-11']);
    });

    test('is clipped to the window', () {
      final t = Timeline();
      for (var d = 1; d <= 31; d++) {
        t.add('2026-03-${d.toString().padLeft(2, '0')} 12:00', d.isEven ? 0 : 1);
      }
      final week = t.run(Period.lastWeek);
      expect(week.streak.days, 7);
      expect([week.streak.startDate, week.streak.endDate],
          ['2026-03-25', '2026-03-31']);
      expect(t.run(Period.wholeChat).streak.days, 31);
    });

    test('a day with only a call or a deleted message breaks the streak', () {
      final t = Timeline()
        ..add('2026-03-01 12:00', 0)
        ..add('2026-03-02 12:00', 1, kind: MessageKind.call)
        ..add('2026-03-02 12:01', 1, kind: MessageKind.deleted)
        ..add('2026-03-03 12:00', 1);
      final r = t.run(Period.wholeChat);
      expect(r.streak.days, 1);
      expect(r.streak.startDate, '2026-03-03');
      expect(r.silentDays.count, 1);
    });

    test('a single day', () {
      final t = Timeline()
        ..add('2026-03-01 12:00', 0)
        ..add('2026-03-01 12:05', 1);
      final r = t.run(Period.wholeChat);
      expect(r.streak.days, 1);
      expect([r.streak.startDate, r.streak.endDate],
          ['2026-03-01', '2026-03-01']);
    });
  });

  group('who starts conversations', () {
    test('six hours after their OWN message: exactly, and one second less', () {
      final t = Timeline()
        ..add('2026-03-01 08:00:00', 0) // first message of the window: A starts
        ..add('2026-03-01 08:05:00', 1) // a reply
        ..add('2026-03-01 14:04:59', 1) // own message, 5 h 59 m 59 s: no start
        ..add('2026-03-01 20:04:59', 1) // own message, exactly 6 h: B starts
        ..add('2026-03-01 20:10:00', 0) // a reply
        ..add('2026-03-02 02:09:59', 0) // own message, 5 h 59 m 59 s: no start
        ..add('2026-03-02 08:10:00', 0); // own message, 6 h 1 s: A starts
      final r = t.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [2, 1]);
      expect(r.conversationStarts.total, 3);
      expect(r.conversationStarts.leader, 0);
    });

    test('after the OTHER person: a late reply to an unanswered start, a start '
        'after a natural end', () {
      final t = Timeline()
        ..add('2026-03-01 08:00:00', 0) // A starts
        ..add('2026-03-01 14:00:00', 1) // exactly 6 h: a late reply
        ..add('2026-03-02 09:00:00', 0) // overnight, nothing open: A starts
        ..add('2026-03-05 21:00:00', 1) // three and a half days: a late reply
        ..add('2026-03-06 08:00:00', 1); // 11 h after their own: B starts
      final r = t.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [2, 1]);
      expect(r.conversationStarts.leader, 0);
      expect(r.fastestReplier.perSender[0].replies, 0);
      expect(r.fastestReplier.perSender[1].replies, 2);
    });

    test('more than 14 days is a start, whoever wrote last', () {
      final exactly = Timeline()
        ..add('2026-03-01 08:00:00', 0)
        ..add('2026-03-15 08:00:00', 1); // exactly 14 days: a late reply
      expect(exactly.run(Period.wholeChat).conversationStarts.perSender, [1, 0]);

      final longer = Timeline()
        ..add('2026-03-01 08:00:00', 0)
        ..add('2026-03-15 08:00:01', 1) // one second more: B starts
        ..add('2026-04-20 08:00:00', 1); // weeks after their own: B starts
      final r = longer.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [1, 2]);
      expect(r.fastestReplier.perSender[1].replies, 0);
    });

    test('calls, deleted, blank and system lines neither start nor answer', () {
      final t = Timeline()
        ..add('2026-03-01 08:00', 0) // A starts
        ..add('2026-03-01 08:30', 1, kind: MessageKind.call)
        ..add('2026-03-01 09:00', 1, kind: MessageKind.deleted)
        ..add('2026-03-01 09:30', 1, kind: MessageKind.blank)
        ..add('2026-03-01 10:00', 1, kind: MessageKind.system)
        ..add('2026-03-01 14:00', 0); // still waiting: a follow-up
      final r = t.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [1, 0]);
      expect([for (final x in r.fastestReplier.perSender) x.replies], [0, 0]);
    });

    test('a tie has no leader', () {
      final t = Timeline()
        ..add('2026-03-01 08:00', 0) // A starts
        ..add('2026-03-01 08:01', 1)
        ..add('2026-03-02 08:00', 1); // B starts
      final r = t.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [1, 1]);
      expect(r.conversationStarts.leader, isNull);
    });

    test('the first message of the window is decided from the history', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-24 23:30', 1) // the day before the window
        ..add('2026-03-25 00:10', 0) // first of the window: a reply
        ..add('2026-03-25 00:20', 1) // minutes later: a reply
        ..add('2026-03-31 10:00', 1); // days after their own: B starts
      final week = t.run(Period.lastWeek);
      expect(week.startDate, '2026-03-25');
      expect(week.conversationStarts.perSender, [0, 1]);
      // Whole chat: A's first message, B after 23 days, B on the last day.
      expect(t.run(Period.wholeChat).conversationStarts.perSender, [1, 2]);
    });

    test('the gap is measured from the previous message even before the '
        'window', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-24 20:00', 1) // B starts, the day before the window
        ..add('2026-03-25 00:10', 1) // first of the window: a follow-up
        ..add('2026-03-25 06:10', 1) // 6 h on, still waiting: a follow-up
        ..add('2026-03-31 10:00', 0); // a late reply to 24 March
      final week = t.run(Period.lastWeek);
      expect(week.conversationStarts.perSender, [0, 0]);
      expect(week.conversationStarts.leader, isNull);
      expect(week.fastestReplier.perSender[0].replies, 1);
      expect(week.fastestReplier.perSender[0].longestSeconds,
          (6 * 24 + 14) * 3600);
    });
  });

  group('days with no messages', () {
    test('whole chat: ranges between the first and last day', () {
      final t = Timeline()
        ..add('2026-03-01 12:00', 0)
        ..add('2026-03-02 12:00', 1)
        ..add('2026-03-05 12:00', 0)
        ..add('2026-03-10 12:00', 1);
      final r = t.run(Period.wholeChat);
      expect(r.silentDays.count, 6);
      expect([
        for (final x in r.silentDays.ranges) [x.startDate, x.endDate, x.days]
      ], [
        ['2026-03-03', '2026-03-04', 2],
        ['2026-03-06', '2026-03-09', 4],
      ]);
    });

    test('rolling window: the first day CAN be silent', () {
      final t = Timeline()
        ..add('2026-03-01 12:00', 0)
        ..add('2026-03-27 12:00', 1)
        ..add('2026-03-31 12:00', 0);
      final r = t.run(Period.lastWeek);
      expect(r.startDate, '2026-03-25');
      expect(r.silentDays.count, 5);
      expect([
        for (final x in r.silentDays.ranges) [x.startDate, x.endDate, x.days]
      ], [
        ['2026-03-25', '2026-03-26', 2],
        ['2026-03-28', '2026-03-30', 3],
      ]);
    });

    test('whole chat: the first and last day always have a message', () {
      final t = Timeline()
        ..add('2026-03-01 12:00', 0)
        ..add('2026-03-04 12:00', 1);
      final r = t.run(Period.wholeChat);
      expect(r.silentDays.ranges.first.startDate, '2026-03-02');
      expect(r.silentDays.ranges.last.endDate, '2026-03-03');
    });

    test('no gaps: zero and an empty list', () {
      final t = Timeline()
        ..add('2026-03-01 12:00', 0)
        ..add('2026-03-02 12:00', 1);
      final r = t.run(Period.wholeChat);
      expect(r.silentDays.count, 0);
      expect(r.silentDays.ranges, isEmpty);
    });
  });

  group('most active day', () {
    test('most countable messages; ties go to the most recent day', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-01 10:01', 0)
        ..add('2026-03-01 10:02', 1)
        ..add('2026-03-02 10:00', 0)
        ..add('2026-03-02 10:01', 1)
        ..add('2026-03-02 10:02', 1)
        ..add('2026-03-02 10:03', 1, kind: MessageKind.call) // not countable
        ..add('2026-03-03 10:00', 0);
      final r = t.run(Period.wholeChat);
      expect(r.mostActiveDay.date, '2026-03-02');
      expect(r.mostActiveDay.total, 3);
      expect(r.mostActiveDay.perSender, [1, 2]);
    });

    test('only days inside the window compete', () {
      final t = Timeline();
      for (var i = 0; i < 5; i++) {
        t.add('2026-03-01 10:0$i', 0);
      }
      t
        ..add('2026-03-30 10:00', 1)
        ..add('2026-03-31 10:00', 0)
        ..add('2026-03-31 10:01', 1);
      expect(t.run(Period.lastWeek).mostActiveDay.date, '2026-03-31');
      expect(t.run(Period.wholeChat).mostActiveDay.date, '2026-03-01');
    });
  });

  group('fastest replier: the share of replies within an hour', () {
    const day = 86400;

    FastestReplierStat pingPong(List<int> b, List<int> a,
            {ChatSource source = ChatSource.whatsapp,
            bool minutePrecision = false,
            bool asks = false}) =>
        (Timeline(source: source, minutePrecision: minutePrecision)
              ..pingPong('2026-03-01 08:00', b, a, asks: asks))
            .run(Period.wholeChat)
            .fastestReplier;

    /// [late] waits of [slow] seconds, the rest of [n] waits of [fast].
    List<int> waits(int n, int late, {int fast = 120, int slow = 7200}) => [
          for (var i = 0; i < n; i++) i < late ? slow : fast,
        ];

    test('a wait runs from the reference of the other run: its first message',
        () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-01 10:01', 0)
        ..add('2026-03-01 11:30', 0) // follow-ups never reset the wait
        ..add('2026-03-01 11:32', 1) // B: 92 minutes after 10:00
        ..add('2026-03-01 11:33', 1) // a follow-up, not a reply
        ..add('2026-03-01 11:35', 0); // A: 3 minutes after 11:32
      final f = t.run(Period.wholeChat).fastestReplier;
      final [a, b] = f.perSender;
      expect([b.replies, b.withinHour, b.percent], [1, 0, 0]);
      expect([b.usualSeconds, b.longestSeconds], [92 * 60, 92 * 60]);
      expect([a.replies, a.withinHour, a.percent], [1, 1, 100]);
      expect([a.usualSeconds, a.longestSeconds], [180, 180]);
      expect(f.available, isFalse, reason: 'fewer than ten replies each');
      expect(f.winner, isNull);
      expect(f.tie, isFalse);
      expect(f.sharedPercent, isNull);
    });

    test('60 minutes is within the hour; one second more is not', () {
      final t = Timeline()
        ..add('2026-03-01 10:00:00', 0)
        ..add('2026-03-01 11:00:00', 1)
        ..add('2026-03-01 12:00:01', 0);
      final f = t.run(Period.wholeChat).fastestReplier;
      expect([f.perSender[1].replies, f.perSender[1].withinHour], [1, 1]);
      expect([f.perSender[0].replies, f.perSender[0].withinHour], [1, 0]);
      expect([f.perSender[1].percent, f.perSender[0].percent], [100, 0]);
    });

    test('overnight and multi-day answers to a question or an open start are '
        'replies', () {
      final t = Timeline()
        ..add('2026-03-01 23:00', 0)
        ..add('2026-03-02 09:00', 1) // overnight, 10 h
        ..add('2026-03-02 09:05', 0, asks: true) // 5 minutes
        ..add('2026-03-05 09:05', 1) // three days
        ..add('2026-03-05 09:06', 0); // 1 minute
      final f = t.run(Period.wholeChat).fastestReplier;
      final b = f.perSender[1];
      expect([b.replies, b.withinHour, b.percent], [2, 0, 0]);
      expect(b.usualSeconds, isNull, reason: 'no wait under six hours');
      expect(b.usual, isNull);
      expect(b.longest, const WithinTime(3, 'day'));
      expect(b.longestFrom, '2026-03-02');
      final a = f.perSender[0];
      expect([a.replies, a.withinHour, a.percent], [2, 2, 100]);
      expect(a.usualSeconds, 180, reason: 'the median of 300 s and 60 s');
    });

    test('exactly 14 days is a reply; one second more is not', () {
      final t = Timeline()
        ..add('2026-03-01 08:00:00', 0)
        ..add('2026-03-15 08:00:00', 1) // exactly 14 days
        ..add('2026-03-29 08:00:01', 0) // one second more: excluded
        ..add('2026-03-29 08:01:01', 1);
      final f = t.run(Period.wholeChat).fastestReplier;
      expect(f.perSender[0].replies, 0);
      expect(f.perSender[0].percent, isNull);
      expect(f.perSender[0].longest, isNull);
      expect(f.perSender[0].longestFrom, isNull);
      expect([f.perSender[1].replies, f.perSender[1].withinHour], [2, 1]);
      expect(f.perSender[1].longest, const WithinTime(14, 'day'));
      expect(f.perSender[1].longestFrom, '2026-03-01');
    });

    test('the usual time is the median of the waits under six hours', () {
      final f = pingPong(
        [60, 120, 180, 240, 300, 360, 420, 480, 540, 600],
        [30, 30, 30, 30, 30, 21599, 21600, 2 * day, 3 * day, 30],
        asks: true,
      );
      expect(f.perSender[1].usualSeconds, 330);
      expect(f.perSender[1].usual, const WithinTime(6, 'minute'));
      // 30 six times and 21599; the three waits of 6 h and more are left out.
      expect(f.perSender[0].usualSeconds, 30);
      expect(f.perSender[0].usual, const WithinTime(0, WithinTime.underMinute));
      expect(f.perSender[0].percent, 60);
      expect(f.perSender[0].longest, const WithinTime(3, 'day'));
    });

    test('calls, deleted, blank and system (reaction) lines are ignored', () {
      for (final source in ChatSource.values) {
        for (final kind in [
          MessageKind.call,
          MessageKind.deleted,
          MessageKind.blank,
          MessageKind.system,
        ]) {
          final t = Timeline(source: source)
            ..add('2026-03-01 10:00', 0)
            ..add('2026-03-01 10:01', 1, kind: kind) // not a reply
            ..add('2026-03-01 10:02', 0, kind: kind) // not the last message
            ..add('2026-03-01 12:00', 1); // two hours after 10:00
          final b = t.run(Period.wholeChat).fastestReplier.perSender[1];
          expect([b.replies, b.withinHour], [1, 0], reason: kind.name);
          expect(b.longestSeconds, 7200, reason: kind.name);
        }
      }
    });

    test('a media message or a caption answers like a text', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0, kind: _photo)
        ..add('2026-03-01 10:05', 1, kind: _voice);
      final b = t.run(Period.wholeChat).fastestReplier.perSender[1];
      expect([b.replies, b.withinHour], [1, 1]);
    });

    test('window edge: the reply must be inside, the question may be before',
        () {
      final t = Timeline()
        ..add('2026-03-20 10:00', 0)
        ..add('2026-03-20 10:01', 1, asks: true) // both before the window
        ..add('2026-03-24 23:59', 0) // question before the window…
        ..add('2026-03-25 00:01', 1, asks: true) // …answered inside: counts
        ..add('2026-03-31 12:00', 0); // six and a half days: counts
      final week = t.run(Period.lastWeek).fastestReplier;
      expect(week.perSender[1].replies, 1);
      expect(week.perSender[1].usualSeconds, 120);
      expect(week.perSender[1].longestFrom, '2026-03-24',
          reason: 'the wait began before the window');
      expect([week.perSender[0].replies, week.perSender[0].withinHour], [1, 0]);
      final whole = t.run(Period.wholeChat).fastestReplier;
      expect(whole.perSender[1].replies, 2);
      expect(whole.perSender[1].usualSeconds, 90);
      expect(whole.perSender[0].replies, 2);
    });

    test('the longest wait is the most recent of equal ones', () {
      final t = Timeline()
        ..add('2026-03-01 08:00', 0)
        ..add('2026-03-03 08:00', 1) // two days
        ..add('2026-03-03 08:01', 0, asks: true)
        ..add('2026-03-05 08:01', 1); // two days again
      final b = t.run(Period.wholeChat).fastestReplier.perSender[1];
      expect(b.longest, const WithinTime(2, 'day'));
      expect(b.longestFrom, '2026-03-03');
    });

    test('the higher share wins, whatever the speed while chatting', () {
      // B answers in seconds but leaves 2 of 20 for two hours; A always takes
      // half an hour.
      final f = pingPong(
        waits(20, 2, fast: 5),
        List.filled(20, 1800),
      );
      expect(f.available, isTrue);
      expect(f.tie, isFalse);
      expect(f.winner, 0);
      expect([f.perSender[0].percent, f.perSender[1].percent], [100, 90]);
      expect(f.sharedPercent, 95);
    });

    // The owner's chat (3 Dec 2026): both answer within minutes while
    // chatting, but one person leaves about 14 questions for one to three
    // days. Without the question mark the conversation had ended naturally,
    // and the same message is that person's start (the owner's rule).
    group('owner case: fast while chatting, sometimes silent for days', () {
      AnalysisResult run({
        ChatSource source = ChatSource.whatsapp,
        bool minutePrecision = false,
        bool asks = true,
      }) {
        final t = Timeline(source: source, minutePrecision: minutePrecision);
        var now = Timeline.ms('2026-01-05 10:00');
        void say(int sender, int afterSeconds, {bool asks = false}) {
          now += afterSeconds * 1000;
          t.addAt(now, sender, asks: asks);
        }

        say(0, 0);
        for (var episode = 0; episode < 14; episode++) {
          for (var i = 0; i < 6; i++) {
            say(1, 120);
            say(0, 120, asks: asks && i == 5);
          }
          say(1, (1 + episode % 3) * day); // one, two or three days later
          say(0, 120);
        }
        return t.run(Period.wholeChat);
      }

      test('the other person wins', () {
        for (final r in [
          run(),
          run(minutePrecision: true),
          run(source: ChatSource.instagram),
        ]) {
          final f = r.fastestReplier;
          expect(f.available, isTrue);
          expect(f.winner, 0);
          expect(f.tie, isFalse);
          // A: 98 replies, all within the hour. B: 14 x 6 + 14 late.
          expect([f.perSender[0].replies, f.perSender[0].withinHour], [98, 98]);
          expect([f.perSender[1].replies, f.perSender[1].withinHour], [98, 84]);
          expect([f.perSender[0].percent, f.perSender[1].percent], [100, 86]);
        }
      });

      test('both are equally fast while chatting', () {
        final f = run().fastestReplier;
        expect([for (final s in f.perSender) s.usualSeconds], [120, 120]);
        expect([for (final s in f.perSender) s.usual],
            List.filled(2, const WithinTime(2, 'minute')));
      });

      test('the longest wait is there, with the day it began', () {
        final f = run().fastestReplier;
        expect(f.perSender[1].longest, const WithinTime(3, 'day'));
        expect(f.perSender[1].longestSeconds, 3 * day);
        // The last three-day wait, in the twelfth episode.
        expect(f.perSender[1].longestFrom, '2026-01-26');
        expect(f.perSender[0].longest, const WithinTime(2, 'minute'));
      });

      test('the late replies are not conversation starts', () {
        expect(run().conversationStarts.perSender, [1, 0]);
      });

      test('without the question marks they are starts, and nobody was slow',
          () {
        final r = run(asks: false);
        expect(r.conversationStarts.perSender, [1, 14]);
        expect(r.fastestReplier.perSender[1].replies, 84);
        expect(r.fastestReplier.perSender[1].longest,
            const WithinTime(2, 'minute'));
        expect(r.fastestReplier.tie, isTrue);
      });
    });

    test('fewer than ten replies for either person: unavailable', () {
      final nine = pingPong(List.filled(10, 60), List.filled(9, 7200));
      expect(nine.perSender[1].replies, 10);
      expect(nine.perSender[0].replies, 9);
      expect(nine.available, isFalse);
      expect(nine.winner, isNull);
      expect(nine.tie, isFalse);
      expect(nine.sharedPercent, isNull);

      expect(pingPong(List.filled(10, 60), List.filled(10, 7200)).available,
          isTrue);
    });

    test('a wait of more than 14 days does not count towards the ten', () {
      final f = pingPong(
        List.filled(11, 60),
        [...List.filled(9, 60), 15 * day, 60],
      );
      expect(f.perSender[0].replies, 10);
      expect(f.available, isTrue);
      final fewer = pingPong(
        List.filled(10, 60),
        [...List.filled(9, 60), 15 * day],
      );
      expect(fewer.perSender[0].replies, 9);
      expect(fewer.available, isFalse);
    });

    test('availability is per window', () {
      final t = Timeline()
        ..pingPong('2026-03-01 10:00', List.filled(10, 60), List.filled(10, 600))
        ..add('2026-03-31 10:00', 0)
        ..add('2026-03-31 10:02', 1);
      expect(t.run(Period.wholeChat).fastestReplier.available, isTrue);
      final week = t.run(Period.lastWeek).fastestReplier;
      expect(week.available, isFalse);
      expect(week.perSender[1].replies, 1);
    });

    group('ties', () {
      test('the same share', () {
        final f = pingPong(List.filled(10, 5), List.filled(10, 3600));
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
        expect(f.sharedPercent, 100);
      });

      test('less than 2 points apart', () {
        // 100 % against 59 of 60 (98.33 %).
        final f = pingPong(List.filled(60, 60), waits(60, 1));
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
        expect([f.perSender[1].percent, f.perSender[0].percent], [100, 98]);
        expect(f.sharedPercent, 99, reason: '119 of 120 together');
      });

      test('exactly 2 points apart is not a tie', () {
        // 100 % against 49 of 50 (98 %).
        final f = pingPong(List.filled(50, 60), waits(50, 1));
        expect(f.tie, isFalse);
        expect(f.winner, 1);
      });

      test('judged on the exact shares, not the rounded ones', () {
        // 58 of 60 (96.67 %) and 57 of 60 (95 %): they read 97 and 95, two
        // apart, but the real difference is 1.67 points.
        final f = pingPong(waits(60, 2), waits(60, 3));
        expect([f.perSender[1].percent, f.perSender[0].percent], [97, 95]);
        expect(f.tie, isTrue);
        expect(f.sharedPercent, 96);
      });

      test('nobody within the hour', () {
        final f = pingPong(List.filled(10, 7200), List.filled(10, 10800));
        expect(f.tie, isTrue);
        expect(f.sharedPercent, 0);
      });

      test('close shares: fewer waits over 24 hours wins', () {
        // Both 49 of 50; A's late one is 25 hours, B's two hours.
        final f = pingPong(
          waits(50, 1),
          waits(50, 1, slow: day + 3600),
          asks: true,
        );
        expect([f.perSender[0].percent, f.perSender[1].percent], [98, 98]);
        expect([f.perSender[0].overDay, f.perSender[1].overDay], [1, 0]);
        expect(f.winner, 1);
        expect(f.tie, isFalse);
        expect(f.byLongWaits, isTrue);
      });

      test('close shares: the winner by long waits can have the lower share',
          () {
        // A: 58 of 60, none over a day. B: 59 of 60, one of two days.
        final f = pingPong(
          waits(60, 1, slow: 2 * day),
          waits(60, 2),
          asks: true,
        );
        expect([f.perSender[0].percent, f.perSender[1].percent], [97, 98]);
        expect(f.winner, 0);
        expect(f.byLongWaits, isTrue);
      });

      test('close shares, as many waits over 24 hours: a tie', () {
        final f = pingPong(
          waits(50, 1, slow: 2 * day),
          waits(50, 1, slow: 3 * day),
          asks: true,
        );
        expect([for (final x in f.perSender) x.overDay], [1, 1]);
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
        expect(f.byLongWaits, isFalse);
      });

      test('exactly 24 hours is not over 24 hours', () {
        final f = pingPong(
          waits(50, 1, slow: day),
          waits(50, 1, slow: day + 1),
          asks: true,
        );
        expect([f.perSender[0].overDay, f.perSender[1].overDay], [1, 0]);
        expect(f.winner, 1);
      });

      test('when the shares are 2 points apart, long waits do not matter', () {
        // A: 49 of 50, with a wait of two days. B: 47 of 50, two hours each.
        final f = pingPong(
          waits(50, 3),
          waits(50, 1, slow: 2 * day),
          asks: true,
        );
        expect(f.winner, 0);
        expect(f.byLongWaits, isFalse);
      });

      test('different numbers of replies', () {
        // A: 10 of 10. B: 9 of 11 (81.8 %).
        final f = pingPong(waits(11, 2), List.filled(10, 60));
        expect(f.perSender[1].replies, 11);
        expect(f.tie, isFalse);
        expect(f.winner, 0);
        expect(f.sharedPercent, 90, reason: '19 of 21');
      });
    });

    group('minute precision (WhatsApp on Android)', () {
      test('replies in the same minute are real replies within the hour', () {
        final f = pingPong(
          List.filled(10, 0),
          [0, 0, 0, 0, 0, 60, 60, 60, 60, 60],
          minutePrecision: true,
        );
        expect(f.available, isTrue);
        expect([f.perSender[1].replies, f.perSender[1].withinHour], [10, 10]);
        expect(f.perSender[1].usualSeconds, 0);
        expect(f.perSender[1].usual,
            const WithinTime(0, WithinTime.underMinute));
        expect(f.perSender[1].longest,
            const WithinTime(0, WithinTime.underMinute));
        expect(f.perSender[0].usualSeconds, 30);
        expect(f.perSender[0].longest, const WithinTime(1, 'minute'));
        expect(f.tie, isTrue);
        expect(f.sharedPercent, 100);
      });

      test('60 minutes on the clock is within the hour, 61 is not', () {
        final f = pingPong(
          List.filled(10, 3600),
          List.filled(10, 3660),
          minutePrecision: true,
        );
        expect(f.perSender[1].percent, 100);
        expect(f.perSender[0].percent, 0);
        expect(f.winner, 1);
      });
    });

    group('second precision (iPhone WhatsApp, Instagram)', () {
      for (final source in ChatSource.values) {
        test('${source.name}: the same rules', () {
          final f = pingPong(
            waits(20, 1, fast: 20),
            waits(20, 4, fast: 100),
            source: source,
          );
          expect(f.winner, 1);
          expect([f.perSender[1].percent, f.perSender[0].percent], [95, 80]);
          expect(f.perSender[1].usual,
              const WithinTime(0, WithinTime.underMinute));
          expect(f.perSender[0].usual, const WithinTime(2, 'minute'));
          expect(f.perSender[0].longest, const WithinTime(2, 'hour'));
        });
      }
    });

    test('a reply stamped before the question counts as zero, not negative',
        () {
      final t = Timeline()
        ..add('2026-03-01 10:05', 0)
        ..add('2026-03-01 10:04', 1);
      final b = t.run(Period.wholeChat).fastestReplier.perSender[1];
      expect(b.usualSeconds, 0);
      expect(b.longestSeconds, 0);
      expect(b.percent, 100);
    });

    test('the stat survives JSON, with and without replies', () {
      for (final t in [
        Timeline()..pingPong('2026-03-01 08:00', waits(12, 2), waits(12, 1)),
        Timeline()..add('2026-03-01 08:00', 0)..add('2026-03-29 08:00', 1),
      ]) {
        final f = t.run(Period.wholeChat).fastestReplier;
        final json = jsonDecode(jsonEncode(f.toJson())) as Map<String, Object?>;
        expect(FastestReplierStat.fromJson(json).toJson(), f.toJson());
      }
    });

    test('helpers: median, percentage, tie rule and the shown times', () {
      expect(medianSeconds([]).isNaN, isTrue);
      expect(medianSeconds([5]), 5);
      expect(medianSeconds([3, 1, 2]), 2);
      expect(medianSeconds([4, 1, 3, 2]), 2.5);
      expect(medianSeconds([0, 0, 0, 60]), 0);

      expect(sharePercent(0, 0), 0);
      expect(sharePercent(0, 10), 0);
      expect(sharePercent(10, 10), 100);
      expect(sharePercent(97, 100), 97);
      expect(sharePercent(2, 3), 67);
      expect(sharePercent(1, 8), 13, reason: '12.5 rounds up');
      expect(sharePercent(999, 1000), 99, reason: '100 only for all of them');
      expect(sharePercent(1, 1000), 1, reason: '0 only for none');

      bool tie(int wa, int na, int wb, int nb) =>
          areSharesClose(withinA: wa, repliesA: na, withinB: wb, repliesB: nb);
      expect(tie(10, 10, 10, 10), isTrue);
      expect(tie(0, 10, 0, 500), isTrue);
      expect(tie(100, 100, 98, 100), isFalse, reason: 'exactly 2 points');
      expect(tie(98, 100, 100, 100), isFalse);
      expect(tie(1000, 1000, 981, 1000), isTrue, reason: '1.9 points');
      expect(tie(500000, 500000, 490001, 500000), isTrue,
          reason: 'large chats stay exact');
      expect(tie(500000, 500000, 490000, 500000), isFalse);

      List<Object> within(double s) {
        final w = WithinTime.ofSeconds(s);
        return [w.value, w.unit];
      }

      expect(within(0), [0, WithinTime.underMinute]);
      expect(within(59), [0, WithinTime.underMinute]);
      expect(within(59.9), [0, WithinTime.underMinute]);
      expect(within(60), [1, 'minute']);
      expect(within(61), [2, 'minute']);
      expect(within(3599), [60, 'minute']);
      expect(within(3600), [1, 'hour']);
      expect(within(5399), [1, 'hour']);
      expect(within(5400), [2, 'hour']);
      expect(within(9000), [3, 'hour']);

      List<Object> wait(double s) {
        final w = WithinTime.ofWait(s);
        return [w.value, w.unit];
      }

      expect(wait(0), [0, WithinTime.underMinute]);
      expect(wait(59.9), [0, WithinTime.underMinute]);
      expect(wait(60), [1, 'minute']);
      expect(wait(89), [1, 'minute']);
      expect(wait(90), [2, 'minute']);
      expect(wait(3569), [59, 'minute']);
      expect(wait(3570), [1, 'hour'], reason: 'never "60 minutes"');
      expect(wait(36000), [10, 'hour']);
      expect(wait(86400), [24, 'hour']);
      expect(wait(170999), [47, 'hour']);
      expect(wait(171000), [2, 'day'], reason: '47.5 hours');
      expect(wait(3 * 86400), [3, 'day']);
      expect(wait(14 * 86400), [14, 'day']);
    });
  });

  test('the result is plain JSON', () {
    final t = Timeline()
      ..pingPong('2026-03-01 10:00', List.filled(10, 120), List.filled(10, 3660))
      ..add('2026-03-03 10:00', 0, kind: _photo, laugh: true, hits: 2);
    final r = t.run(Period.wholeChat, word: 'x');
    final decoded =
        jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>;
    expect(decoded['source'], 'whatsapp');
    expect(decoded['participants'], ['A', 'B']);
    expect(decoded['effectivePeriod'], 'wholeChat');
    expect(decoded['cardVariant'], 'typed');
    expect((decoded['totalMessages']! as Map)['total'], 22);
    expect((decoded['fastestReplier']! as Map)['winner'], 1);
    expect((decoded['silentDays']! as Map)['count'], 1);
    expect((decoded['streak']! as Map)['days'], 1);
    expect((decoded['customWord']! as Map)['word'], 'x');
    for (final key in [
      'totalMessages', 'reels', 'photosAndStickers', 'mediaShared', 'voice',
      'laughs', 'conversationStarts', 'customWord', 'streak', 'silentDays',
      'mostActiveDay', 'fastestReplier',
    ]) {
      expect((decoded[key]! as Map).containsKey('available'), isTrue,
          reason: '$key has an available flag');
    }
  });

  test('day helpers', () {
    expect(dayIndexOf(0), 0);
    expect(dayIndexOf(86399999), 0);
    expect(dayIndexOf(86400000), 1);
    expect(dayIndexOf(-1), -1);
    expect(isoDate(0), '1970-01-01');
    expect(isoDate(dayIndexOf(Timeline.ms('2026-12-01 21:00'))), '2026-12-01');
  });
}
