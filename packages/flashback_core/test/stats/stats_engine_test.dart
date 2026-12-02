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

  group('who starts conversations (6-hour gap)', () {
    test('first message, exactly six hours, and one second less', () {
      final t = Timeline()
        ..add('2026-03-01 08:00:00', 0) // first message of the chat: A starts
        ..add('2026-03-01 08:05:00', 1) // a reply
        ..add('2026-03-01 14:05:00', 0) // exactly 6 h later: A starts
        ..add('2026-03-01 20:04:59', 1) // 5 h 59 m 59 s: not a start
        ..add('2026-03-02 09:00:00', 1) // 12 h 55 m: B starts
        ..add('2026-03-02 14:59:00', 0, kind: MessageKind.call) // ignored
        ..add('2026-03-02 15:00:00', 0); // exactly 6 h after B: A starts
      final r = t.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [3, 1]);
      expect(r.conversationStarts.total, 4);
      expect(r.conversationStarts.leader, 0);
    });

    test('a tie has no leader', () {
      final t = Timeline()
        ..add('2026-03-01 08:00', 0)
        ..add('2026-03-02 08:00', 1);
      final r = t.run(Period.wholeChat);
      expect(r.conversationStarts.perSender, [1, 1]);
      expect(r.conversationStarts.leader, isNull);
    });

    test('the gap looks at the previous message even before the window', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-24 23:30', 1) // the day before the window
        ..add('2026-03-25 00:10', 0) // 40 minutes later: not a start
        ..add('2026-03-31 10:00', 1); // days later: B starts
      final week = t.run(Period.lastWeek);
      expect(week.startDate, '2026-03-25');
      expect(week.conversationStarts.perSender, [0, 1]);
      expect(t.run(Period.wholeChat).conversationStarts.perSender, [1, 2]);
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

  group('fastest replier', () {
    test('a reply is measured from the LAST message of the other run', () {
      final t = Timeline()
        ..add('2026-03-01 10:00', 0)
        ..add('2026-03-01 10:01', 0)
        ..add('2026-03-01 10:05', 0)
        ..add('2026-03-01 10:07', 1) // B replies 120 s after 10:05
        ..add('2026-03-01 10:08', 1) // a follow-up, not a reply
        ..add('2026-03-01 10:10', 0); // A replies 120 s after 10:08
      final f = t.run(Period.wholeChat).fastestReplier;
      expect(f.perSender[1].replies, 1);
      expect(f.perSender[1].medianSeconds, 120);
      expect(f.perSender[0].replies, 1);
      expect(f.perSender[0].medianSeconds, 120);
      expect(f.available, isFalse, reason: 'fewer than ten replies each');
      expect(f.winner, isNull);
      expect(f.tie, isFalse);
    });

    test('gaps of six hours or more are new conversations, not replies', () {
      final t = Timeline()
        ..add('2026-03-01 08:00:00', 0)
        ..add('2026-03-01 13:59:59', 1) // 5 h 59 m 59 s: a reply
        ..add('2026-03-02 08:00:00', 0) // a start
        ..add('2026-03-02 14:00:00', 1); // exactly 6 h: a start, not a reply
      final r = t.run(Period.wholeChat);
      expect(r.fastestReplier.perSender[1].replies, 1);
      expect(r.fastestReplier.perSender[1].medianSeconds, 21599);
      expect(r.fastestReplier.perSender[0].replies, 0);
      expect(r.fastestReplier.perSender[0].medianSeconds, isNull);
      expect(r.conversationStarts.perSender, [2, 1]);
    });

    test('window edge: the reply must be inside, the question may be before',
        () {
      final t = Timeline()
        ..add('2026-03-20 10:00', 0)
        ..add('2026-03-20 10:01', 1) // both before the window
        ..add('2026-03-24 23:59', 0) // question before the window…
        ..add('2026-03-25 00:01', 1) // …answered inside it: counts
        ..add('2026-03-31 12:00', 0);
      final week = t.run(Period.lastWeek).fastestReplier;
      expect(week.perSender[1].replies, 1);
      expect(week.perSender[1].medianSeconds, 120);
      expect(week.perSender[0].replies, 0);
      final whole = t.run(Period.wholeChat).fastestReplier;
      expect(whole.perSender[1].replies, 2);
      expect(whole.perSender[1].medianSeconds, 90);
    });

    test('median wins; "usually within X" is rounded up to minutes', () {
      final t = Timeline()
        ..pingPong('2026-03-01 10:00', List.filled(10, 120), List.filled(10, 600));
      final f = t.run(Period.wholeChat).fastestReplier;
      expect(f.available, isTrue);
      expect(f.tie, isFalse);
      expect(f.winner, 1);
      expect(f.perSender[1].replies, 10);
      expect(f.perSender[1].medianSeconds, 120);
      expect([f.perSender[1].withinValue, f.perSender[1].withinUnit],
          [2, 'minute']);
      expect(f.perSender[0].medianSeconds, 600);
      expect([f.perSender[0].withinValue, f.perSender[0].withinUnit],
          [10, 'minute']);
    });

    test('the median ignores outliers; even counts average the middle two', () {
      final t = Timeline()
        ..pingPong(
          '2026-03-01 10:00',
          [60, 120, 180, 240, 300, 360, 420, 480, 540, 600],
          [30, 30, 30, 30, 30, 30, 30, 30, 30, 20000],
        );
      final f = t.run(Period.wholeChat).fastestReplier;
      expect(f.perSender[1].medianSeconds, 330);
      expect(f.perSender[0].replies, 10);
      expect(f.perSender[0].medianSeconds, 30,
          reason: 'one 5.5-hour reply does not move the median');
      expect(f.winner, 0);
    });

    test('fewer than ten replies for either person: unavailable', () {
      final nine = Timeline()
        ..pingPong('2026-03-01 10:00', List.filled(10, 60), List.filled(9, 600));
      final f = nine.run(Period.wholeChat).fastestReplier;
      expect(f.perSender[1].replies, 10);
      expect(f.perSender[0].replies, 9);
      expect(f.available, isFalse);
      expect(f.winner, isNull);
      expect(f.tie, isFalse);

      final ten = Timeline()
        ..pingPong('2026-03-01 10:00', List.filled(10, 60), List.filled(10, 600));
      expect(ten.run(Period.wholeChat).fastestReplier.available, isTrue);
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
      FastestReplierStat run(int b, int a) => (Timeline()
            ..pingPong('2026-03-01 08:00', List.filled(10, b), List.filled(10, a)))
          .run(Period.wholeChat)
          .fastestReplier;

      test('medians less than one minute apart', () {
        final f = run(120, 170);
        expect(f.available, isTrue);
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
      });

      test('exactly one minute apart is not a tie by the minute rule', () {
        final f = run(120, 180);
        expect(f.tie, isFalse);
        expect(f.winner, 1);
      });

      test('less than 10 % apart', () {
        final f = run(1000, 1099);
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
      });

      test('exactly 10 % apart is not a tie', () {
        final f = run(900, 1000);
        expect(f.tie, isFalse);
        expect(f.winner, 1);
      });

      test('clearly apart', () {
        final f = run(1200, 1000);
        expect(f.tie, isFalse);
        expect(f.winner, 0);
      });
    });

    group('minute precision (WhatsApp on Android)', () {
      test('many zero-minute replies: the median is 0 and is kept', () {
        final t = Timeline(minutePrecision: true)
          ..pingPong(
            '2026-03-01 08:00',
            [0, 0, 0, 0, 0, 0, 60, 60, 60, 60, 60], // B: 11 replies, median 0
            [0, 0, 0, 0, 0, 60, 60, 60, 60, 60], // A: 10 replies, median 30
          );
        final f = t.run(Period.wholeChat).fastestReplier;
        expect(f.available, isTrue);
        expect(f.perSender[1].medianSeconds, 0);
        expect(f.perSender[0].medianSeconds, 30);
        expect(f.tie, isTrue, reason: '30 seconds apart');
        expect([f.perSender[1].withinValue, f.perSender[1].withinUnit],
            [0, WithinTime.underMinute],
            reason: 'a 0 median reads "under a minute", never "1 minute"');
      });

      test('both medians zero: a tie', () {
        final t = Timeline(minutePrecision: true)
          ..pingPong('2026-03-01 08:00', List.filled(10, 0), List.filled(10, 0));
        final f = t.run(Period.wholeChat).fastestReplier;
        expect(f.perSender[0].medianSeconds, 0);
        expect(f.perSender[1].medianSeconds, 0);
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
      });

      test('zero against two minutes: the zero side wins', () {
        final t = Timeline(minutePrecision: true)
          ..pingPong(
              '2026-03-01 08:00', List.filled(10, 0), List.filled(10, 120));
        final f = t.run(Period.wholeChat).fastestReplier;
        expect(f.tie, isFalse);
        expect(f.winner, 1);
        expect([f.perSender[1].withinValue, f.perSender[1].withinUnit],
            [0, WithinTime.underMinute]);
        expect([f.perSender[0].withinValue, f.perSender[0].withinUnit],
            [2, 'minute']);
      });

      // The owner's real Android chat (2 Dec 2026): one median 0 minutes,
      // the other 1 minute. The card named a winner although both read
      // "within one minute". With minute timestamps that is a tie.
      test('owner case: 0 against 1 minute is a tie', () {
        final t = Timeline(minutePrecision: true)
          ..pingPong(
              '2026-03-01 08:00', List.filled(12, 60), List.filled(12, 0));
        final f = t.run(Period.wholeChat).fastestReplier;
        expect(f.available, isTrue);
        expect(f.perSender[0].medianSeconds, 0);
        expect(f.perSender[1].medianSeconds, 60);
        expect(f.tie, isTrue);
        expect(f.winner, isNull);
        expect([f.perSender[0].withinValue, f.perSender[0].withinUnit],
            [0, WithinTime.underMinute]);
        expect([f.perSender[1].withinValue, f.perSender[1].withinUnit],
            [1, 'minute']);
      });

      test('one minute against two minutes is a tie too', () {
        final t = Timeline(minutePrecision: true)
          ..pingPong(
              '2026-03-01 08:00', List.filled(10, 120), List.filled(10, 60));
        final f = t.run(Period.wholeChat).fastestReplier;
        expect(f.tie, isTrue);
      });

      test('a difference of more than one minute names a winner', () {
        final t = Timeline(minutePrecision: true)
          ..pingPong(
              '2026-03-01 08:00', List.filled(10, 180), List.filled(10, 60));
        final f = t.run(Period.wholeChat).fastestReplier;
        expect(f.tie, isFalse);
        expect(f.winner, 0);
      });
    });

    group('second precision (iPhone WhatsApp, Instagram)', () {
      for (final source in ChatSource.values) {
        test('${source.name}: 20 s against 100 s names a winner', () {
          final t = Timeline(source: source)
            ..pingPong(
                '2026-03-01 08:00', List.filled(10, 100), List.filled(10, 20));
          final f = t.run(Period.wholeChat).fastestReplier;
          expect(f.tie, isFalse, reason: 'the labels differ');
          expect(f.winner, 0);
          expect([f.perSender[0].withinValue, f.perSender[0].withinUnit],
              [0, WithinTime.underMinute]);
          expect([f.perSender[1].withinValue, f.perSender[1].withinUnit],
              [2, 'minute']);
        });

        test('${source.name}: 20 s against 75 s is a tie (under a minute '
            'apart)', () {
          final t = Timeline(source: source)
            ..pingPong(
                '2026-03-01 08:00', List.filled(10, 75), List.filled(10, 20));
          expect(t.run(Period.wholeChat).fastestReplier.tie, isTrue);
        });

        test('${source.name}: two medians under a minute are a tie', () {
          final t = Timeline(source: source)
            ..pingPong(
                '2026-03-01 08:00', List.filled(10, 50), List.filled(10, 5));
          final f = t.run(Period.wholeChat).fastestReplier;
          expect(f.tie, isTrue, reason: 'both read "under a minute"');
        });

        test('${source.name}: the same label after rounding is a tie', () {
          // 61 s and 119 s both read "within 2 minutes".
          final t = Timeline(source: source)
            ..pingPong(
                '2026-03-01 08:00', List.filled(10, 119), List.filled(10, 61));
          final f = t.run(Period.wholeChat).fastestReplier;
          expect(f.tie, isTrue);
          // 1 h 1 min and 1 h 29 min both read "within 1 hour", although
          // 28 minutes apart.
          final h = Timeline(source: source)
            ..pingPong('2026-03-01 08:00', List.filled(10, 5340),
                List.filled(10, 3660));
          expect(h.run(Period.wholeChat).fastestReplier.tie, isTrue);
        });
      }
    });

    test('a reply stamped before the question counts as zero, not negative',
        () {
      final t = Timeline()
        ..add('2026-03-01 10:05', 0)
        ..add('2026-03-01 10:04', 1);
      final f = t.run(Period.wholeChat).fastestReplier;
      expect(f.perSender[1].medianSeconds, 0);
    });

    test('helpers: median, tie rule and "within" rounding', () {
      expect(medianSeconds([]).isNaN, isTrue);
      expect(medianSeconds([5]), 5);
      expect(medianSeconds([3, 1, 2]), 2);
      expect(medianSeconds([4, 1, 3, 2]), 2.5);
      expect(medianSeconds([0, 0, 0, 60]), 0);

      expect(isReplyTie(0, 0), isTrue);
      expect(isReplyTie(0, 59), isTrue);
      expect(isReplyTie(0, 60), isFalse);
      expect(isReplyTie(0, 60, minutePrecision: true), isTrue);
      expect(isReplyTie(60, 120, minutePrecision: true), isTrue);
      expect(isReplyTie(60, 121, minutePrecision: true), isFalse);
      expect(isReplyTie(3600, 3900), isTrue, reason: 'under 10 % of 3900');
      expect(isReplyTie(3600, 4000), isTrue, reason: 'both "1 hour"');
      expect(isReplyTie(3600, 5400), isFalse, reason: '1 hour vs 2 hours');
      expect(isReplyTie(600, 700), isFalse, reason: '10 vs 12 minutes');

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
    });
  });

  test('the result is plain JSON', () {
    final t = Timeline()
      ..pingPong('2026-03-01 10:00', List.filled(10, 120), List.filled(10, 600))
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
