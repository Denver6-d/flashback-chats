// Exact rows of every invented fixture (test/fixtures/instagram_invented).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';
import '../support/ig_zips.dart';
import '../support/zip_builder.dart';

void main() {
  late Map<String, Uint8List> fx;
  setUpAll(() async => fx = await loadFixtures('instagram_invented'));

  /// Parses one thread made of [files] (message_1 first).
  Future<IgChat> parse(List<Uint8List> files) async {
    final export = await IgExport.open([
      sourceOf(buildZip([
        for (var i = 0; i < files.length; i++)
          TestZipEntry('$inbox/example_1/message_${i + 1}.json', files[i]),
      ])),
    ]);
    return parseInstagramThread(export.thread(0), localTime: localPlus3);
  }

  Future<IgChat> fixture(String name) =>
      parse([fx['${name}_message_1.json']!]);

  List<(int, MessageKind, String)> rows(IgChat c) => [
        for (var i = 0; i < c.table.length; i++)
          (c.table.senderAt(i), c.table.kindAt(i), c.textAt(i)),
      ];

  const text = MessageKind.text;

  test('mojibake: every text, name, laugh and question', () async {
    final c = await fixture('mojibake');
    expect(c.meta.participants, ['سارة مثال', 'Omar Example']);
    expect(rows(c), [
      (1, text, 'صباح الخير'),
      (0, text, 'ههههه 😂'),
      (1, text, 'plain ascii, lol'),
      (0, text, '😭'),
      (1, text, 'café'),
      (0, text, 'سلام'),
      (1, text, 'وينك؟'),
      (0, text, 'ڕێبوار 👩‍👩‍👧 ❤️'),
    ]);
    expect([for (var i = 0; i < 8; i++) c.table.hasLaugh(i)],
        [false, true, true, true, false, false, false, false]);
    expect([for (var i = 0; i < 8; i++) c.table.asks(i)],
        [false, false, false, false, false, false, true, false]);
    // 07:00 UTC is 10:00 in a zone three hours ahead.
    expect([c.table.timeAt(0), c.table.timeAt(7)],
        [at(2026, 3, 2, 10, 0), at(2026, 3, 2, 10, 7)]);
    expect(c.meta.source, ChatSource.instagram);
    expect(c.meta.mediaTyping, MediaTyping.full);
    expect([c.meta.firstMs, c.meta.lastMs],
        [at(2026, 3, 2, 10, 0), at(2026, 3, 2, 10, 7)]);
  });

  test('three files, newest first, become one thread in order', () async {
    final c = await parse([
      fx['split_message_1.json']!,
      fx['split_message_2.json']!,
      fx['split_message_3.json']!,
    ]);
    expect(rows(c), [
      for (var i = 0; i < 11; i++) (i.isEven ? 0 : 1, text, 'split ${i + 1}'),
    ]);
    for (var i = 1; i < 11; i++) {
      expect(c.table.timeAt(i), greaterThan(c.table.timeAt(i - 1)));
    }
  });

  test('shares: one row each, reels exactly', () async {
    final c = await fixture('shares');
    const reel = MessageKind.reel, link = MessageKind.linkShare;
    expect(rows(c), [
      (0, reel, ''),
      (1, reel, ''),
      (0, reel, ''),
      (1, reel, ''),
      (0, reel, ''),
      (1, MessageKind.postShare, ''),
      (0, MessageKind.storyShare, ''),
      (1, MessageKind.gif, ''),
      (0, MessageKind.gif, ''),
      for (var i = 9; i < 17; i++) (i.isEven ? 0 : 1, link, ''),
      (0, MessageKind.otherShare, ''), // only share_text
      (1, reel, 'شوف هذا هههه'), // a typed comment
      (0, MessageKind.otherShare, ''), // the attachment is gone
      (1, reel, ''), // no content at all
    ]);
    final result = analyze(c.table, c.meta, period: Period.wholeChat);
    expect(result.reels.available, isTrue);
    expect(result.reels.perSender, [3, 4]);
    expect(result.cardVariant, CardVariant.instagram);
    expect(result.totalMessages.perSender, [11, 10]);
    // «هههه» in the typed comment only: neither person wrote the text of a
    // shared post.
    expect(result.laughs.perSender, [0, 1]);
  });

  test(
      'lines that Instagram writes: attachments count, calls and reactions '
      'do not', () async {
    final c = await fixture('system');
    const call = MessageKind.call, other = MessageKind.otherShare;
    expect(rows(c), [
      (0, other, ''),
      (1, other, ''),
      (0, other, ''),
      (1, other, ''),
      // Four reactions are gone.
      (0, call, ''),
      (1, call, ''),
      (0, call, ''),
      (1, call, ''),
      (0, call, ''),
      (1, call, ''),
      (0, text, 'Liked a message from you'),
      (1, text, 'Reacted badly to your message'),
      (0, text, 'I missed an audio call'),
      (1, text, 'Audio call ended early'),
      (0, text, 'أرسلت مرفقًا لك'),
    ]);
    expect(c.meta.systemLines, 4);
    final result = analyze(c.table, c.meta, period: Period.wholeChat);
    expect(result.totalMessages.perSender, [5, 4]);
  });

  test('media and calls by their keys', () async {
    final c = await fixture('media');
    expect(rows(c), [
      (0, MessageKind.voice, ''),
      (1, MessageKind.photo, ''),
      (0, MessageKind.photo, ''), // .webp counts as a photo
      (1, MessageKind.video, ''),
      (0, MessageKind.photo, 'صورتي هههه'),
      (1, MessageKind.call, ''),
      (0, MessageKind.blank, ''),
      (1, text, 'nice'),
      (0, text, 'ok'),
    ]);
    final result = analyze(c.table, c.meta, period: Period.wholeChat);
    expect(result.totalMessages.perSender, [4, 3]);
    expect(result.voice.perSender, [1, 0]);
    expect(result.laughs.perSender, [1, 0], reason: 'a caption counts');
  });

  test('a deleted account is a person like any other', () async {
    final c = await fixture('deleted');
    expect(c.meta.participants, ['Instagram User', 'Omar Example']);
    expect(rows(c), [
      (0, text, 'hello'),
      (1, text, 'hi, how are you?'),
      (0, text, 'fine'),
    ]);
  });

  group('who is who', () {
    Future<IgChat> chat(List<String> people, List<String> senders) => parse([
          igThreadFile(people, [
            for (var i = 0; i < senders.length; i++)
              igMessage(senders[i], 1000 * (i + 1), content: 'm$i'),
          ]),
        ]);
    List<int> senders(IgChat c) =>
        [for (var i = 0; i < c.table.length; i++) c.table.senderAt(i)];

    test('the order is the one of the export, not who wrote first', () async {
      final c = await chat(['A', 'B'], ['B', 'A', 'B']);
      expect(c.meta.participants, ['A', 'B']);
      expect(senders(c), [1, 0, 1]);
    });

    test('a renamed account is the person who never writes', () async {
      final first = await chat(['A', 'B'], ['Instagram User', 'B', 'B']);
      expect(first.meta.participants, ['A', 'B']);
      expect(senders(first), [0, 1, 1]);
      final second = await chat(['A', 'B'], ['A', 'Instagram User', 'A']);
      expect(second.meta.participants, ['A', 'B']);
      expect(senders(second), [0, 1, 0]);
    });

    test('a list that names one person only', () async {
      final c = await chat(['A'], ['A', 'Instagram User', 'A']);
      expect(c.meta.participants, ['A', 'Instagram User']);
      expect(senders(c), [0, 1, 0]);
    });

    test('the list decides: three people in it are a group', () async {
      for (final senders in [
        ['A', 'B', 'C'],
        ['A', 'B'],
      ]) {
        await expectLater(chat(['A', 'B', 'C'], senders),
            throwsFlashback(FlashbackErrorCode.groupChat));
      }
      // A third name that is not in the list is left out (owner, 3 Dec 2026).
      final c = await chat(['A', 'B'], ['A', 'C', 'B', 'C', 'A']);
      expect(c.meta.participants, ['A', 'B']);
      expect(rows(c), [(0, text, 'm0'), (1, text, 'm2'), (0, text, 'm4')]);
    });

    test('a name that is not in the list does not make two people', () async {
      await expectLater(chat(['A', 'B'], ['A', 'C', 'A']),
          throwsFlashback(FlashbackErrorCode.oneSidedChat));
      await expectLater(chat(['A', 'B'], ['C', 'C']),
          throwsFlashback(FlashbackErrorCode.emptyChat));
    });

    test('one-sided and empty threads', () async {
      await expectLater(chat(['A', 'B'], ['A', 'A']),
          throwsFlashback(FlashbackErrorCode.oneSidedChat));
      await expectLater(chat(['A', 'A'], ['A', 'A']),
          throwsFlashback(FlashbackErrorCode.oneSidedChat));
      await expectLater(chat(['A', 'B'], []),
          throwsFlashback(FlashbackErrorCode.emptyChat));
      await expectLater(
          parse([
            igThreadFile([
              'A',
              'B',
            ], [
              igMessage('A', 1, content: 'You missed an audio call'),
              igMessage('B', 2, content: 'Liked a message'),
            ]),
          ]),
          throwsFlashback(FlashbackErrorCode.emptyChat));
    });
  });

  test('messages of the same millisecond keep their order', () async {
    final c = await parse([
      igThreadFile([
        'A',
        'B',
      ], [
        igMessage('A', 1000, content: 'first'),
        igMessage('B', 1000, content: 'second'),
        igMessage('A', 1000, content: 'third'),
      ]),
    ]);
    expect([for (final r in rows(c)) r.$3], ['first', 'second', 'third']);
  });

  test('files that are out of order are sorted by time', () async {
    final c = await parse([
      igThreadFile([
        'A',
        'B',
      ], [
        igMessage('A', 3000, content: 'c'),
        igMessage('B', 1000, content: 'a'),
      ]),
      igThreadFile([
        'A',
        'B',
      ], [
        igMessage('A', 4000, content: 'd'),
        igMessage('B', 2000, content: 'b'),
      ]),
    ]);
    expect([for (final r in rows(c)) r.$3], ['a', 'b', 'c', 'd']);
  });

  test('a file that is not a thread file', () async {
    for (final bad in ['', '[]', '{"messages": 1}', 'not json', '{']) {
      await expectLater(parse([Uint8List.fromList(utf8.encode(bad))]),
          throwsFlashback(FlashbackErrorCode.notInstagram),
          reason: bad);
    }
  });

  test('the same start and reply rules as WhatsApp', () async {
    int t(int day, int hour, int minute) =>
        DateTime.utc(2026, 3, day, hour, minute).millisecondsSinceEpoch;
    final c = await parse([
      igThreadFile([
        'A',
        'B',
      ], [
        igMessage('A', t(2, 20, 0), content: 'hi'),
        igMessage('B', t(2, 20, 1), content: 'hello'),
        igMessage('A', t(2, 20, 2), content: 'وينك؟'),
        // A reaction and a call in between change nothing.
        igMessage('B', t(2, 20, 3), content: 'Liked a message'),
        igMessage('B', t(2, 20, 4),
            content: 'Audio call ended', extra: {'call_duration': 3}),
        igMessage('A', t(3, 6, 0), content: 'صباح الخير'),
        igMessage('B', t(3, 6, 5), content: 'hi'),
      ]),
    ]);
    final r = analyze(c.table, c.meta, period: Period.wholeChat);
    expect(r.conversationStarts.perSender, [1, 0]);
    final b = r.fastestReplier.perSender[1];
    expect([b.replies, b.withinHour], [2, 1]);
    expect(b.longestSeconds, 10 * 3600 + 180, reason: 'from the question');
  });

  test('the custom word is counted in typed text only', () async {
    final c = await parse([
      igThreadFile([
        'A',
        'B',
      ], [
        igMessage('A', 1, content: 'حبيبي وحبيبي'),
        igMessage('B', 2, content: 'You sent an attachment.', extra: {
          'share': {
            'link': 'https://www.instagram.com/p/x/',
            'share_text': mojibake('حبيبي'),
          },
        }),
        igMessage('B', 3, content: 'يا حبيبي'),
      ]),
    ]);
    c.countWord(CustomWordMatcher.tryCreate('حبيبي')!);
    expect([for (var i = 0; i < 3; i++) c.table.wordHitsAt(i)], [2, 0, 1]);
    c.countWord(CustomWordMatcher.tryCreate('attachment')!);
    expect([for (var i = 0; i < 3; i++) c.table.wordHitsAt(i)], [0, 0, 0]);
  });

  test('the remembered time zone gives the same time for every hour', () {
    final clock = DeviceClock();
    for (var h = 0; h < 24 * 400; h++) {
      final utc = DateTime.utc(2025, 9, 1).millisecondsSinceEpoch + h * 3600000.0;
      expect(clock(utc), deviceLocalTime(utc), reason: '$h hours');
    }
  });

  test('the device time zone is used when none is given', () {
    final ms = DateTime.utc(2026, 7, 1, 12).millisecondsSinceEpoch;
    final local = DateTime.fromMillisecondsSinceEpoch(ms);
    expect(
        deviceLocalTime(ms.toDouble()),
        DateTime.utc(local.year, local.month, local.day, local.hour,
                local.minute)
            .millisecondsSinceEpoch);
  });
}
