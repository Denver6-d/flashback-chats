// The owner's eleven cases for "who starts" and "fastest replier"
// (docs/plan.md, section 8.2), each through the parser and the stats engine,
// on invented WhatsApp text. A is Sara, B is Omar.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

/// A WhatsApp chat written line by line. Monday is 2 March 2026.
class _Chat {
  final StringBuffer _text = StringBuffer();
  static const _names = ['Sara Test', 'Omar Test'];

  void say(String when, int sender, String text) {
    final t = DateTime.parse('${when.replaceFirst(' ', 'T')}Z');
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    _text.writeln(
      '${t.month}/${t.day}/${t.year % 100}, '
      '$h:${'${t.minute}'.padLeft(2, '0')}\u{202F}${t.hour < 12 ? 'am' : 'pm'} - '
      '${_names[sender]}: $text',
    );
  }

  /// A quick exchange of [rounds] messages each way, two minutes apart,
  /// opened by A and ended by B at [when] + 4 x rounds - 2 minutes.
  void active(String when, {int rounds = 5}) {
    var t = DateTime.parse('${when.replaceFirst(' ', 'T')}Z');
    for (var i = 0; i < rounds * 2; i++) {
      final clock = t.toIso8601String();
      say(clock.substring(0, 16).replaceFirst('T', ' '), i % 2, 'ok');
      t = t.add(const Duration(minutes: 2));
    }
  }

  Future<AnalysisResult> run([Period period = Period.wholeChat]) async {
    final source =
        MemoryByteSource(Uint8List.fromList(utf8.encode(_text.toString())));
    final chat = await parseWhatsAppChat(source, now: testNow);
    return analyze(chat.table, chat.meta, period: period);
  }
}

List<int> _starts(AnalysisResult r) => r.conversationStarts.perSender;
List<int> _replies(AnalysisResult r) =>
    [for (final s in r.fastestReplier.perSender) s.replies];
double? _longest(AnalysisResult r, int sender) =>
    r.fastestReplier.perSender[sender].longestSeconds;

const _a = 0, _b = 1;
const _hour = 3600;

void main() {
  group('the owner\'s cases', () {
    test('1. "hi" without an answer, two days later the other writes: a reply',
        () async {
      final c = _Chat()
        ..say('2026-03-02 10:00', _a, 'hi')
        ..say('2026-03-04 20:00', _b, 'hello');
      final r = await c.run();
      expect(_starts(r), [1, 0]);
      expect(_replies(r), [0, 1]);
      expect(_longest(r, _b), 58 * _hour);
    });

    test('2. a follow-up "??" does not reset the wait or start again', () async {
      final c = _Chat()
        ..say('2026-03-02 10:00', _a, 'hi')
        ..say('2026-03-04 20:00', _a, '??')
        ..say('2026-03-04 20:02', _b, 'hello');
      final r = await c.run();
      expect(_starts(r), [1, 0]);
      expect(_replies(r), [0, 1]);
      expect(_longest(r, _b), 58 * _hour + 120, reason: 'from Monday 10:00');
      expect(r.fastestReplier.perSender[_b].longestFrom, '2026-03-02');
    });

    test('3. "good night" ended the chat: the next morning is a start',
        () async {
      final c = _Chat()
        ..active('2026-03-02 22:00')
        ..say('2026-03-02 23:00', _a, 'good night')
        ..say('2026-03-03 09:00', _b, 'good morning');
      final r = await c.run();
      expect(_starts(r), [1, 1]);
      // B's five replies are those of the active chat.
      expect(_replies(r), [5, 5]);
      expect(_longest(r, _b)!, lessThanOrEqualTo(_hour));
    });

    for (final question in ['where are you?', 'وينك؟']) {
      test('4. the last message was «$question»: a late reply', () async {
        final c = _Chat()
          ..active('2026-03-02 22:00')
          ..say('2026-03-02 23:00', _a, question)
          ..say('2026-03-03 09:00', _b, 'sorry, I was asleep');
        final r = await c.run();
        expect(_starts(r), [1, 0]);
        expect(_replies(r), [5, 6]);
        expect(_longest(r, _b), 10 * _hour);
        expect(r.fastestReplier.perSender[_b].withinHour, 5);
      });
    }

    test('5. a fast chat of five quick bursts each way', () async {
      final c = _Chat();
      var minute = 0;
      for (var burst = 0; burst < 10; burst++) {
        for (var i = 0; i < 3; i++) {
          final clock = '${minute ~/ 60 + 10}:${'${minute % 60}'.padLeft(2, '0')}';
          c.say('2026-03-02 $clock', burst % 2, 'ok');
          minute++;
        }
      }
      final r = await c.run();
      expect(_starts(r), [1, 0]);
      expect(_replies(r), [4, 5], reason: 'the first burst opens the chat');
      for (final side in r.fastestReplier.perSender) {
        expect(side.withinHour, side.replies);
        expect(side.percent, 100);
      }
    });

    test('6. more than 14 days: a start, and no reply', () async {
      final c = _Chat()
        ..say('2026-03-02 10:00', _a, 'are you there?')
        ..say('2026-03-16 10:01', _b, 'hello');
      final r = await c.run();
      expect(_starts(r), [1, 1]);
      expect(_replies(r), [0, 0]);
      // The same for the same person.
      final own = _Chat()
        ..say('2026-03-02 10:00', _a, 'hi')
        ..say('2026-03-16 10:01', _a, 'hi again')
        ..say('2026-03-16 10:05', _b, 'hello');
      final o = await own.run();
      expect(_starts(o), [2, 0]);
      expect(_longest(o, _b), 240, reason: 'from the second start');
    });

    test('7. "bye" at night, "hi" in the morning by the same person', () async {
      final c = _Chat()
        ..active('2026-03-02 22:00')
        ..say('2026-03-02 23:00', _a, 'bye')
        ..say('2026-03-03 09:00', _a, 'hi')
        ..say('2026-03-03 09:05', _b, 'hello');
      final r = await c.run();
      expect(_starts(r), [2, 0]);
      expect(_replies(r), [5, 6]);
      final b = r.fastestReplier.perSender[_b];
      expect(b.longestSeconds, 300, reason: 'from 09:00, not from 23:00');
      expect(b.longestFrom, '2026-03-03');
    });

    group('8. the edge of the window (25 to 31 March)', () {
      _Chat edge() => _Chat()..say('2026-03-01 10:00', _a, 'hi');

      test('a reply inside counts with its whole wait from before', () async {
        final c = edge()
          ..say('2026-03-23 10:00', _a, 'hi') // unanswered, before the window
          ..say('2026-03-26 10:00', _b, 'hello')
          ..say('2026-03-31 10:00', _b, 'hi');
        final r = await c.run(Period.lastWeek);
        expect(r.startDate, '2026-03-25');
        expect(_replies(r), [0, 1]);
        expect(_longest(r, _b), 72 * _hour);
        expect(r.fastestReplier.perSender[_b].longestFrom, '2026-03-23');
        expect(_starts(r), [0, 1], reason: 'only B re-opening on 31 March');
      });

      test('the first message inside is a reply when the chat was open',
          () async {
        final c = edge()
          ..say('2026-03-24 23:30', _a, 'hi')
          ..say('2026-03-25 00:10', _b, 'hello') // first inside
          ..say('2026-03-31 10:00', _a, 'hi');
        final r = await c.run(Period.lastWeek);
        expect(_replies(r), [0, 1]);
        expect(_starts(r), [1, 0], reason: 'A on 31 March, not B on 25 March');
      });

      test('the first message inside is a start when the chat had ended',
          () async {
        final c = edge()
          ..say('2026-03-24 10:00', _a, 'hi')
          ..say('2026-03-24 10:05', _b, 'hello')
          ..say('2026-03-25 09:00', _a, 'good morning') // first inside
          ..say('2026-03-31 09:00', _b, 'hi');
        final r = await c.run(Period.lastWeek);
        expect(_starts(r), [1, 0]);
        expect(_replies(r), [0, 1], reason: 'B on 31 March, 6 days late');
      });
    });

    test('9. the longest wait belongs to the person who replied late', () async {
      final c = _Chat()
        ..active('2026-03-02 22:00')
        ..say('2026-03-02 23:00', _a, 'are you coming?')
        ..say('2026-03-05 23:00', _b, 'sorry')
        ..say('2026-03-05 23:10', _a, 'fine');
      final r = await c.run();
      expect(_longest(r, _b), 72 * _hour);
      expect(r.fastestReplier.perSender[_b].longestFrom, '2026-03-02');
      expect(_longest(r, _a), 42 * 60, reason: 'hers, from 22:18 to 23:00');
    });

    test('10. a question keeps the wait running over a "good morning"',
        () async {
      final c = _Chat()
        ..active('2026-03-02 22:00')
        ..say('2026-03-02 23:00', _a, 'وينك؟')
        ..say('2026-03-03 09:00', _a, 'صباح الخير')
        ..say('2026-03-03 09:05', _b, 'hello');
      final r = await c.run();
      expect(_starts(r), [1, 0], reason: 'no start for A at 09:00');
      // One reply each in the five rounds, then A at 23:00 and B at 09:05.
      expect(_replies(r), [5, 6]);
      expect(_longest(r, _b), 10 * _hour + 300, reason: 'from 23:00');
      final b = r.fastestReplier.perSender[_b];
      expect(b.longestFrom, '2026-03-02');
      expect(b.withinHour, 5);
    });

    for (final link in [
      'https://youtube.com/watch?v=x',
      'youtube.com/watch?v=x',
      'شوف https://www.instagram.com/reel/abc/?igsh=MTIz',
    ]) {
      test('11. a link is not a question: «$link»', () async {
        final c = _Chat()
          ..active('2026-03-02 22:00')
          ..say('2026-03-02 23:00', _a, link)
          ..say('2026-03-03 09:00', _b, 'good morning');
        final r = await c.run();
        expect(_starts(r), [1, 1]);
        expect(_replies(r), [5, 5]);
        expect(_longest(r, _b)!, lessThanOrEqualTo(_hour));
      });
    }
  });

  group('the rules one by one', () {
    Turn after(
      double gapHours, {
      required bool sameSender,
      bool awaiting = false,
      bool asks = false,
    }) {
      final c = TurnClassifier();
      var t = 0.0;
      if (awaiting) {
        c.add(t, 0, asks: asks);
      } else {
        c.add(t, 1, asks: false);
        t += 60000;
        c.add(t, 0, asks: asks);
      }
      return c.add(t + gapHours * 3600000, sameSender ? 0 : 1, asks: false);
    }

    test('a) the first message, and after more than 14 days', () {
      expect(TurnClassifier().add(0, 0, asks: false), Turn.start);
      for (final same in [true, false]) {
        for (final awaiting in [true, false]) {
          for (final asks in [true, false]) {
            expect(
              after(336.001, sameSender: same, awaiting: awaiting, asks: asks),
              Turn.start,
            );
          }
        }
      }
    });

    test('b) the other person', () {
      Turn other(double h, {bool awaiting = false, bool asks = false}) =>
          after(h, sameSender: false, awaiting: awaiting, asks: asks);
      expect(other(0), Turn.reply);
      expect(other(5.999), Turn.reply);
      expect(other(6), Turn.start);
      expect(other(336), Turn.start);
      for (final h in [6.0, 24.0, 336.0]) {
        expect(other(h, awaiting: true), Turn.reply);
        expect(other(h, asks: true), Turn.reply);
      }
    });

    test('c) the same person', () {
      Turn same(double h, {bool awaiting = false, bool asks = false}) =>
          after(h, sameSender: true, awaiting: awaiting, asks: asks);
      expect(same(0), Turn.continuation);
      expect(same(5.999), Turn.continuation);
      expect(same(6), Turn.start);
      for (final h in [6.0, 24.0, 336.0]) {
        expect(same(h, asks: true), Turn.continuation);
      }
      expect(same(6, awaiting: true), Turn.continuation);
      expect(same(336, awaiting: true), Turn.continuation);
    });

    test('a question anywhere in the run keeps it waiting', () {
      for (final (first, last, expected) in [
        (false, false, Turn.start),
        (true, false, Turn.reply),
        (false, true, Turn.reply),
        (true, true, Turn.reply),
      ]) {
        final c = TurnClassifier()
          ..add(0, 1, asks: false)
          ..add(60000, 0, asks: first)
          ..add(120000, 0, asks: last);
        expect(c.add(120000 + 10 * 3600000, 1, asks: false), expected);
        if (expected == Turn.reply) {
          expect(c.answeredMs, 60000, reason: 'the first message of the run');
        }
      }
    });

    test('the reply ends the waiting; a question in it waits anew', () {
      for (final (asks, expected) in [(false, Turn.start), (true, Turn.reply)]) {
        final c = TurnClassifier()
          ..add(0, 0, asks: true)
          ..add(60000, 1, asks: asks);
        expect(c.add(60000 + 8 * 3600000, 0, asks: false), expected);
      }
    });

    test('follow-ups keep the reference; a re-opening moves it', () {
      final c = TurnClassifier()
        ..add(0, 0, asks: false)
        ..add(3600000, 0, asks: false);
      expect(c.add(7200000, 1, asks: false), Turn.reply);
      expect([c.waitMs, c.answeredMs], [7200000, 0]);
      // B goes quiet, then re-opens seven hours later.
      expect(c.add(7200000 + 7 * 3600000, 1, asks: false), Turn.start);
      expect(c.add(7260000 + 7 * 3600000, 0, asks: false), Turn.reply);
      expect(c.waitMs, 60000);
    });

    test('a message stamped before the one it answers waits zero', () {
      final c = TurnClassifier()..add(600000, 0, asks: false);
      expect(c.add(540000, 1, asks: false), Turn.reply);
      expect(c.waitMs, 0);
    });
  });

  test('the parser marks "?" and "؟" in texts and captions, outside links', () async {
    Future<List<bool>> asks(String text) async {
      final chat = await parseWhatsAppChat(
        MemoryByteSource(Uint8List.fromList(utf8.encode(text))),
        now: testNow,
      );
      return [
        for (var i = 0; i < chat.table.length; i++) chat.table.asks(i),
      ];
    }

    const a = '3/2/26, 9:00\u{202F}am - Sara Test: ';
    const b = '3/2/26, 9:01\u{202F}am - Omar Test: ';
    expect(
      await asks('${a}how are you?\n'
          '${b}وينك؟\n'
          '${a}fine\n'
          '${b}first line\nsecond line?\n'
          '${a}<Media omitted>\n'
          '${b}IMG-20260302-WA0001.jpg (file attached)\nis this it?\n'
          '${a}https://youtube.com/watch?v=x\n'
          '${b}IMG-20260302-WA0002.jpg (file attached)\nhttps://x.com/?s=1\n'
          '${a}https://youtube.com/watch?v=x have you seen it?\n'
          '${b}ok\n'),
      [true, true, false, true, false, true, false, false, true, false],
    );
  });
}
