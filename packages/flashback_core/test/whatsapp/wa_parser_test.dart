// Parser behaviour on small inline chats (all invented).
import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

/// Android English line: `M/D/YY, h:mm pm - rest`.
String a(String date, String time, String rest) =>
    '$date, $time - $rest';

void main() {
  group('date order', () {
    test('a first component above 12 means day-first', () async {
      final p = await parseText([
        a('13/1/26', '10:00', 'A: x'),
        a('14/1/26', '10:00', 'B: y'),
      ].join('\n'));
      expect(p.chat.meta.dateOrder, DateOrder.dayMonthYear);
      expect(p.rows[0].tMs, at(2026, 1, 13, 10, 0));
    });

    test('a second component above 12 means month-first', () async {
      final p = await parseText([
        a('1/13/26', '10:00', 'A: x'),
        a('1/14/26', '10:00', 'B: y'),
      ].join('\n'));
      expect(p.chat.meta.dateOrder, DateOrder.monthDayYear);
    });

    test('a 4-digit first component means year-month-day', () async {
      final p = await parseText([
        a('2026-03-04', '10:00', 'A: x'),
        a('2026-03-05', '10:00', 'B: y'),
      ].join('\n'));
      expect(p.chat.meta.dateOrder, DateOrder.yearMonthDay);
      expect(p.rows[0].tMs, at(2026, 3, 4, 10, 0));
    });

    test('no jump either way: the smaller total span wins', () async {
      // Month-first: 5, 6, 7 January. Day-first: 1 May, 1 June, 1 July.
      final p = await parseText([
        a('1/5/26', '10:00', 'A: x'),
        a('1/6/26', '10:00', 'B: y'),
        a('1/7/26', '10:00', 'A: z'),
      ].join('\n'));
      expect(p.chat.meta.dateOrder, DateOrder.monthDayYear);
      expect(p.chat.meta.warnings, isEmpty);

      // Day-first: 5, 6, 7 January. Month-first: 1 May, 1 June, 1 July.
      final q = await parseText([
        a('5/1/26', '10:00', 'A: x'),
        a('6/1/26', '10:00', 'B: y'),
        a('7/1/26', '10:00', 'A: z'),
      ].join('\n'));
      expect(q.chat.meta.dateOrder, DateOrder.dayMonthYear);
      expect(q.rows[0].tMs, at(2026, 1, 5, 10, 0));
    });

    test('a true tie is flagged and uses the verified default per style',
        () async {
      // One single day: nothing in the file can decide.
      final android = await parseText([
        a('3/4/26', '10:00', 'A: x'),
        a('3/4/26', '10:01', 'B: y'),
      ].join('\n'));
      expect(android.chat.meta.warnings,
          contains(ChatWarning.dateOrderAmbiguous));
      expect(android.chat.meta.dateOrder, DateOrder.monthDayYear);

      final arabic = await parseText([
        '٣\u{200F}/٤\u{200F}/٢٠٢٦\u{60C} ١٠:٠٠ ص - A: x',
        '٣\u{200F}/٤\u{200F}/٢٠٢٦\u{60C} ١٠:٠١ ص - B: y',
      ].join('\n'));
      expect(arabic.chat.meta.warnings,
          contains(ChatWarning.dateOrderAmbiguous));
      expect(arabic.chat.meta.dateOrder, DateOrder.dayMonthYear);
      expect(arabic.rows[0].tMs, at(2026, 4, 3, 10, 0));

      final iphone = await parseText([
        '[3/4/26, 10:00:00] A: x',
        '[3/4/26, 10:01:00] B: y',
      ].join('\n'));
      expect(iphone.chat.meta.dateOrder, DateOrder.monthDayYear);
    });

    test('the user answer overrides the default and clears the warning',
        () async {
      final p = await parseText(
        [
          a('3/4/26', '10:00', 'A: x'),
          a('3/4/26', '10:01', 'B: y'),
        ].join('\n'),
        dateOrder: DateOrder.dayMonthYear,
      );
      expect(p.chat.meta.dateOrder, DateOrder.dayMonthYear);
      expect(p.chat.meta.warnings, isEmpty);
      expect(p.rows[0].tMs, at(2026, 4, 3, 10, 0));
    });
  });

  group('lines', () {
    test('continuation lines, including empty ones, belong to the message',
        () async {
      final p = await parseText([
        a('1/13/26', '10:00', 'A: one'),
        '',
        'three ',
        a('1/13/26', '10:01', 'B: next'),
      ].join('\n'));
      expect(p.rows[0].text, 'one\n\nthree ');
      expect(p.rows[1].text, 'next');
    });

    test('CRLF and a BOM are tolerated', () async {
      final p = await parseText('\u{FEFF}${[
        a('1/13/26', '10:00', 'A: one'),
        'two',
        a('1/13/26', '10:01', 'B: next'),
      ].join('\r\n')}\r\n');
      expect(p.rows.map((r) => r.text), ['one\ntwo', 'next']);
    });

    test('text before the first header is skipped and reported', () async {
      final p = await parseText([
        'some stray line',
        '',
        a('1/13/26', '10:00', 'A: one'),
        a('1/13/26', '10:01', 'B: two'),
      ].join('\n'));
      expect(p.rows, hasLength(2));
      expect(p.chat.meta.skippedLines, 1);
      expect(p.chat.meta.warnings, contains(ChatWarning.leadingLinesSkipped));
    });

    test('the body is split at the FIRST ": " and names are kept byte-exact',
        () async {
      final p = await parseText([
        a('1/13/26', '10:00', 'A: note: remember: this'),
        a('1/13/26', '10:01', ' B \u{1F49E}.: hi'),
      ].join('\n'));
      expect(p.chat.meta.participants, ['A', ' B \u{1F49E}.']);
      expect(p.rows[0].text, 'note: remember: this');
      expect(p.rows[1].text, 'hi');
    });

    test('a header in the other style is message text', () async {
      final p = await parseText([
        a('1/13/26', '10:00', 'A: he sent'),
        '[1/13/26, 9:00:00] B: copied line',
        a('1/13/26', '10:01', 'B: yes'),
      ].join('\n'));
      expect(p.rows, hasLength(2));
      expect(p.rows[0].text, 'he sent\n[1/13/26, 9:00:00] B: copied line');
      expect(p.chat.meta.demotedHeaders, 1);
    });

    test('slightly out-of-order timestamps are still messages', () async {
      final p = await parseText([
        a('1/13/26', '10:05', 'A: sent while offline'),
        a('1/13/26', '10:02', 'B: arrived later, stamped earlier'),
        a('1/13/26', '10:06', 'A: ok'),
      ].join('\n'));
      expect(p.rows, hasLength(3));
      expect(p.chat.meta.demotedHeaders, 0);
    });
  });

  group('senders and rejection', () {
    test('a third name that appears once is pasted text, not a group',
        () async {
      final p = await parseText([
        a('1/13/26', '10:00', 'A: he said'),
        a('1/13/26', '10:00', 'C: just this once'),
        a('1/13/26', '10:01', 'B: ok'),
        a('1/13/26', '10:02', 'A: yes'),
        a('1/13/26', '10:03', 'B: sure'),
      ].join('\n'));
      expect(p.chat.meta.participants, ['A', 'B']);
      expect(p.rows, hasLength(4));
      expect(p.rows[0].text, contains('C: just this once'));
    });

    // A third person makes the chat a group only when established: at least
    // five messages on at least two different days (plan 6.3 step 8).
    // The base is a real 1:1 chat: A and B write on three days.
    List<String> withThird(Map<String, List<String>> third) => [
          for (final day in ['1/13/26', '1/14/26', '1/15/26']) ...[
            a(day, '10:00', 'A: hi'),
            ...?third[day],
            a(day, '10:10', 'B: hello'),
            a(day, '10:11', 'A: how are you'),
            a(day, '10:12', 'B: fine'),
          ],
        ];

    test('a third person with five messages on ONE day is a pasted block',
        () async {
      final p = await parseText(withThird({
        '1/14/26': [
          for (var i = 1; i <= 5; i++) a('1/14/26', '10:0$i', 'C: pasted $i'),
        ],
      }).join('\n'));
      expect(p.chat.meta.participants, ['A', 'B']);
      expect(p.rows, hasLength(12));
      expect(p.rows[4].text.split('\n'), hasLength(6),
          reason: 'A\'s message carries the five pasted lines');
      expect(p.chat.meta.pastedLines, 5);
      expect(p.chat.meta.warnings, contains(ChatWarning.pastedLines));
      expect(p.chat.meta.warnings, isNot(contains(ChatWarning.demotedHeaders)));
    });

    test('a third person with four messages on two days is a pasted block',
        () async {
      final p = await parseText(withThird({
        '1/13/26': [a('1/13/26', '10:01', 'C: one'), a('1/13/26', '10:02', 'C: two')],
        '1/15/26': [
          a('1/15/26', '10:01', 'C: three'),
          a('1/15/26', '10:02', 'C: four'),
        ],
      }).join('\n'));
      expect(p.chat.meta.participants, ['A', 'B']);
      expect(p.chat.meta.pastedLines, 4);
      expect(p.rows, hasLength(12));
    });

    test('a third person with five messages on two days makes it a group',
        () async {
      await expectLater(
        parseText(withThird({
          '1/13/26': [
            a('1/13/26', '10:01', 'C: one'),
            a('1/13/26', '10:02', 'C: two'),
            a('1/13/26', '10:03', 'C: three'),
          ],
          '1/14/26': [
            a('1/14/26', '10:01', 'C: four'),
            a('1/14/26', '10:02', 'C: five'),
          ],
        }).join('\n')),
        throwsFlashback(FlashbackErrorCode.groupChat),
      );
    });

    test('the partner is the one active on more days, not the one with more '
        'messages', () async {
      // C has more messages than B, but all on one day: C is the pasted block.
      final p = await parseText([
        a('1/13/26', '10:00', 'A: look'),
        for (var i = 1; i <= 4; i++) a('1/13/26', '10:0$i', 'C: pasted $i'),
        a('1/13/26', '10:05', 'B: ha'),
        a('1/14/26', '10:00', 'A: morning'),
        a('1/14/26', '10:01', 'B: morning'),
      ].join('\n'));
      expect(p.chat.meta.participants, ['A', 'B']);
      expect(p.chat.meta.pastedLines, 4);
    });

    test('a group system line rejects even with two senders', () async {
      for (final line in [
        'A created group "Trip"',
        'A added C',
        'A removed C',
        'C left',
        'A changed the group name from "Trip" to "Trip 2"',
        "A changed this group's icon",
      ]) {
        await expectLater(
          parseText([
            a('1/13/26', '10:00', 'A: x'),
            a('1/13/26', '10:01', line),
            a('1/13/26', '10:02', 'B: y'),
          ].join('\n')),
          throwsFlashback(FlashbackErrorCode.groupChat),
          reason: line,
        );
      }
    });

    test('one-sided: the other person has only calls or deleted messages',
        () async {
      await expectLater(
        parseText([
          a('1/13/26', '10:00', 'A: hello'),
          a('1/13/26', '10:01', 'B: '),
          a('1/13/26', '10:02', 'B: You deleted this message'),
        ].join('\n')),
        throwsFlashback(FlashbackErrorCode.oneSidedChat),
      );
    });

    test('only system lines: empty chat', () async {
      await expectLater(
        parseText(a('1/13/26', '10:00',
            'Messages and calls are end-to-end encrypted.')),
        throwsFlashback(FlashbackErrorCode.emptyChat),
      );
    });

    test('text that is not a WhatsApp export', () async {
      await expectLater(parseText('hello\nworld\n'),
          throwsFlashback(FlashbackErrorCode.notWhatsApp));
      await expectLater(
          parseText(''), throwsFlashback(FlashbackErrorCode.notWhatsApp));
    });
  });

  group('calendar', () {
    test('a 4-digit Hijri year (1448) is rejected', () async {
      await expectLater(
        parseText([
          a('13/6/1448', '10:00', 'A: x'),
          a('14/6/1448', '10:00', 'B: y'),
        ].join('\n')),
        throwsFlashback(FlashbackErrorCode.nonGregorianCalendar),
      );
    });

    test('a 4-digit Hijri year in an Android Arabic export is rejected',
        () async {
      await expectLater(
        parseText([
          '١٣\u{200F}/٦\u{200F}/١٤٤٨\u{60C} ١٠:٠٠ ص - A: x',
          '١٤\u{200F}/٦\u{200F}/١٤٤٨\u{60C} ١٠:٠٠ ص - B: y',
        ].join('\n')),
        throwsFlashback(FlashbackErrorCode.nonGregorianCalendar),
      );
    });

    test('a 2-digit Hijri year (48) is rejected as too far in the future',
        () async {
      for (final yy in ['48', '69']) {
        await expectLater(
          parseText([
            a('13/6/$yy', '10:00', 'A: x'),
            a('14/6/$yy', '10:00', 'B: y'),
          ].join('\n')),
          throwsFlashback(FlashbackErrorCode.nonGregorianCalendar),
          reason: yy,
        );
      }
    });

    test('the first message must be in 2009 or later', () async {
      await expectLater(
        parseText([
          a('31/12/2008', '23:59', 'A: x'),
          a('1/1/2009', '10:00', 'B: y'),
        ].join('\n')),
        throwsFlashback(FlashbackErrorCode.nonGregorianCalendar),
      );
      final p = await parseText([
        a('1/1/2009', '00:00', 'A: x'),
        a('13/1/2009', '10:00', 'B: y'),
      ].join('\n'));
      expect(p.rows.first.tMs, at(2009, 1, 1, 0, 0));
    });

    test('up to 400 days in the future is still accepted', () async {
      // testNow is 2 Dec 2026; 400 days later is 6 Jan 2028.
      final p = await parseText([
        a('13/1/27', '10:00', 'A: x'),
        a('14/1/27', '10:00', 'B: y'),
      ].join('\n'));
      expect(p.rows, hasLength(2));
    });
  });

  group('table and meta', () {
    test('media typing: full, partial, none', () async {
      Future<MediaTyping> typing(List<String> bodies) async {
        final p = await parseText([
          a('1/13/26', '10:00', 'A: hi'),
          for (final b in bodies) a('1/13/26', '10:01', 'B: $b'),
        ].join('\n'));
        return p.chat.meta.mediaTyping;
      }

      expect(await typing(['hello']), MediaTyping.full);
      expect(await typing(['IMG-20260113-WA0001.jpg (file attached)']),
          MediaTyping.full);
      expect(
          await typing([
            'IMG-20260113-WA0001.jpg (file attached)',
            '<Media omitted>',
          ]),
          MediaTyping.partial);
      expect(await typing(['<Media omitted>', '<Media omitted>']),
          MediaTyping.none);
    });

    test('the table grows past its initial capacity', () async {
      final lines = <String>[];
      for (var i = 0; i < 3000; i++) {
        final mm = (i % 60).toString().padLeft(2, '0');
        final hh = 10 + (i ~/ 60) % 10;
        final day = 13 + i ~/ 600;
        lines.add(a('1/$day/26', '$hh:$mm', '${i.isEven ? 'A' : 'B'}: m$i'));
      }
      final p = await parseText(lines.join('\n'));
      expect(p.chat.table.length, 3000);
      expect(p.chat.table.senderAt(2999), 1);
      expect(p.chat.table.timeAt(2999), p.rows[2999].tMs);
      expect(p.chat.meta.lastMs, p.rows.last.tMs);
    });

    test('meta serializes to plain JSON', () async {
      final p = await parseText([
        a('1/13/26', '10:00', 'A: x'),
        a('1/13/26', '10:01', 'B: y'),
      ].join('\n'));
      final json = p.chat.meta.toJson();
      expect(json['source'], 'whatsapp');
      expect(json['participants'], ['A', 'B']);
      expect(json['platform'], 'android');
      expect(json['dateOrder'], 'monthDayYear');
    });
  });
}
