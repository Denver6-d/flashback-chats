// Meta AI inside a chat, people who are not in the list, and threads that
// share a title. Everything is invented.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';
import '../support/ig_zips.dart';
import '../support/zip_builder.dart';

const sara = 'سارة مثال';
const omar = 'Omar Example';

int t(int day, int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 3, day, hour, minute, second).millisecondsSinceEpoch;

/// The messages of a chat that uses every stat. Some hours are chosen so that
/// one message more or less would change who starts and who replies.
List<Map<String, Object?>> humanMessages() => [
      for (var day = 2; day <= 16; day++) ...[
        igMessage(day.isEven ? sara : omar, t(day, 9, 0), content: 'صباح الخير'),
        igMessage(day.isEven ? omar : sara, t(day, 9, 5),
            content: 'ههههه حبيبي'),
        igMessage(sara, t(day, 9, 6), extra: {
          'audio_files': [
            {'uri': 'a.mp4'},
          ],
        }),
        igMessage(omar, t(day, 9, 50), extra: {
          'share': {'link': 'https://www.instagram.com/reel/R$day/'},
        }),
        igMessage(sara, t(day, 12, 0), content: 'وينك؟'),
        igMessage(omar, t(day, 23, 0), content: 'هلا'),
      ],
      // Two silent days (23:00 is the next day where the tests are), and one
      // more start.
      igMessage(sara, t(20, 10, 0), content: 'حبيبي 😭'),
      igMessage(omar, t(20, 10, 30), content: 'lol'),
      igMessage(sara, t(20, 10, 31), content: 'Reacted 😂 to your message '),
      igMessage(omar, t(20, 10, 32),
          content: 'Audio call ended', extra: {'call_duration': 9}),
    ];

/// What Meta AI writes: every kind that is counted, on silent days, before
/// the first and after the last message, and in the middle of runs.
List<Map<String, Object?>> metaMessages([String sender = 'Meta AI']) => [
      igMessage(sender, t(1, 8, 0), content: 'I am here to help ههههه'),
      for (var day = 2; day <= 16; day++) ...[
        // Between a message and its reply, with a question of its own.
        igMessage(sender, t(day, 9, 2), content: 'حبيبي، كيف أساعدك؟'),
        igMessage(sender, t(day, 9, 2, 30), content: 'lol 😂'),
        // In the long pauses: would end the wait, or start a conversation.
        igMessage(sender, t(day, 17, 0), content: 'Anything else?'),
      ],
      igMessage(sender, t(18, 3, 0), extra: {
        'share': {'link': 'https://www.instagram.com/reel/META/'},
      }),
      igMessage(sender, t(18, 3, 1), extra: {
        'photos': [
          {'uri': 'p.jpg'},
        ],
      }),
      igMessage(sender, t(18, 3, 2), extra: {
        'audio_files': [
          {'uri': 'a.mp4'},
        ],
      }),
      igMessage(sender, t(20, 10, 33), content: 'Liked a message'),
      igMessage(sender, t(25, 4, 0), content: 'bye'),
    ];

List<Map<String, Object?>> merged(
  List<Map<String, Object?>> a,
  List<Map<String, Object?>> b,
) =>
    [...a, ...b]..sort((x, y) =>
        (x['timestamp_ms']! as int).compareTo(y['timestamp_ms']! as int));

/// Splits a thread into [count] files, `message_1` the newest.
List<Uint8List> threeFiles(
  List<String> people,
  List<Map<String, Object?>> messages, {
  int count = 3,
}) {
  final size = (messages.length / count).ceil();
  return [
    for (var f = count - 1; f >= 0; f--)
      igThreadFile(
          people,
          messages.sublist(
              f * size, (f + 1) * size > messages.length
                  ? messages.length
                  : (f + 1) * size)),
  ];
}

List<TestZipEntry> thread(String folder, List<Uint8List> files) => [
      for (var i = 0; i < files.length; i++)
        TestZipEntry('$inbox/$folder/message_${i + 1}.json', files[i]),
    ];

/// Another chat, so that the owner of the export (Omar) is known.
List<TestZipEntry> otherChat([String folder = 'khalid_9']) => thread(folder, [
      igThreadFile([
        'Khalid Example',
        omar,
      ], [
        igMessage('Khalid Example', 1000, content: 'hi'),
      ]),
    ]);

Future<AnalysisSession> open(List<TestZipEntry> entries,
    [List<IgConversation>? into]) async {
  final session = AnalysisSession();
  final list = await session.openInstagram([sourceOf(buildZip(entries))]);
  into?.addAll(list);
  return session;
}

/// Everything the app can show about a thread: the list row, the setup
/// screen, and all four periods with a custom word.
Future<Map<String, Object?>> everything(List<Uint8List> files) async {
  final list = <IgConversation>[];
  final session = await open([
    ...thread('sara_1', files),
    ...otherChat(),
  ], list);
  final row = list.firstWhere((c) => c.name == sara);
  final info = await session.selectConversation(row.id, localTime: localPlus3);
  final out = <String, Object?>{
    'isGroup': row.isGroup,
    'isDeletedAccount': row.isDeletedAccount,
    'info': info.toJson(),
  };
  for (final period in Period.values) {
    final r = await session.analyze(period: period, customWord: 'حبيبي');
    out[period.name] = r.toJson();
  }
  return out;
}

Future<IgChat> parse(List<Uint8List> files) async {
  final export = await IgExport.open([
    sourceOf(buildZip(thread('x_1', files))),
  ]);
  return parseInstagramThread(export.thread(0), localTime: localPlus3);
}

List<(int, String)> rows(IgChat c) => [
      for (var i = 0; i < c.table.length; i++)
        (c.table.senderAt(i), c.textAt(i)),
    ];

void main() {
  group('Meta AI inside a 1:1 chat', () {
    late Map<String, Object?> without;
    setUpAll(() async {
      without = await everything(threeFiles([sara, omar], humanMessages()));
    });

    test('the chat the tests compare with uses every stat', () {
      final r = AnalysisResult.fromJson(
          without['wholeChat']! as Map<String, Object?>);
      expect(without['isGroup'], isFalse);
      for (final total in [
        r.totalMessages.total,
        r.laughs.total,
        r.voice.total,
        r.reels.total,
        r.customWord.total,
        r.conversationStarts.total,
      ]) {
        expect(total, greaterThan(0));
      }
      expect(r.silentDays.count, 2);
      expect(r.streak.days, 16);
      expect(r.fastestReplier.available, isTrue);
      for (final p in r.fastestReplier.perSender) {
        expect(p.replies, greaterThanOrEqualTo(10));
      }
    });

    test('scattered over three files: every stat is the same', () async {
      final files =
          threeFiles([sara, omar], merged(humanMessages(), metaMessages()));
      for (final file in files) {
        expect(latin1.decode(file), contains('Meta AI'));
      }
      expect(await everything(files), without);
    });

    test('also in the participants list, at any place in it', () async {
      final messages = merged(humanMessages(), metaMessages());
      for (final people in [
        [sara, omar, 'Meta AI'],
        ['Meta AI', sara, omar],
        [sara, 'Meta AI', omar],
      ]) {
        expect(await everything(threeFiles(people, messages)), without,
            reason: '$people');
      }
    });

    test('in many chats: still not the owner of the export', () async {
      final list = <IgConversation>[];
      await open([
        for (final name in ['A', 'B', 'C'])
          ...thread('${name}_1', [
            igThreadFile([
              name,
              omar,
              'Meta AI',
            ], [
              igMessage(name, 1000, content: 'hi'),
            ]),
          ]),
        ...thread('d_4', [
          igThreadFile(['D', 'Meta AI'], [igMessage('D', 1000, content: 'hi')]),
        ]),
      ], list);
      expect({for (final c in list) c.name}, {'A', 'B', 'C', 'D'});
      expect([for (final c in list) c.isGroup], List.filled(4, false));
    });

    test('a chat with nobody but Meta AI is one-sided, not a crash', () async {
      await expectLater(
          parse([
            igThreadFile([
              'Meta AI',
              omar,
            ], [
              igMessage(omar, 1000, content: 'hi'),
              igMessage('Meta AI', 2000, content: 'hello'),
            ]),
          ]),
          throwsFlashback(FlashbackErrorCode.oneSidedChat));
    });
  });

  group('a sender who is not in the list', () {
    test('left out like Meta AI: every stat is the same', () async {
      final expected =
          await everything(threeFiles([sara, omar], humanMessages()));
      for (final stranger in ['Stranger', 'غريب', 'Instagram User']) {
        expect(
            await everything(threeFiles(
                [sara, omar], merged(humanMessages(), metaMessages(stranger)))),
            expected,
            reason: stranger);
      }
    });

    test('the newest file decides who is in the list', () async {
      // An old file that still names somebody who left.
      final files = [
        igThreadFile([
          'A',
          'B',
        ], [
          igMessage('A', 3000, content: 'c'),
          igMessage('B', 4000, content: 'd'),
        ]),
        igThreadFile([
          'A',
          'B',
          'C',
        ], [
          igMessage('A', 1000, content: 'a'),
          igMessage('C', 2000, content: 'b'),
        ]),
      ];
      expect(rows(await parse(files)), [(0, 'a'), (0, 'c'), (1, 'd')]);
      final list = <IgConversation>[];
      await open(thread('x_1', files), list);
      expect(list.single.isGroup, isFalse);

      // And the other way round.
      await expectLater(parse(files.reversed.toList()),
          throwsFlashback(FlashbackErrorCode.groupChat));
      list.clear();
      await open(thread('x_1', files.reversed.toList()), list);
      expect(list.single.isGroup, isTrue);
    });

    test('the newest file decides, also when its list comes last', () async {
      // The list stands after the messages, so the whole file is read for it;
      // the other file is smaller.
      Uint8List late(List<String> people, int count) =>
          Uint8List.fromList(utf8.encode(jsonEncode({
            'messages': [
              for (var i = 0; i < count; i++)
                igMessage(i.isEven ? 'A' : 'B', 9000 - i,
                    content: fakeMedia(60, i).join()),
            ],
            'participants': [
              for (final p in people) {'name': p},
            ],
            'title': 'x',
          })));
      final list = <IgConversation>[];
      await open(
          thread('x_1', [
            late(['A', 'B'], 400),
            late(['A', 'B', 'C'], 2),
          ]),
          list);
      expect(list.single.isGroup, isFalse);
    });
  });

  group('groups stay groups', () {
    final three = [sara, 'Khalid Example', omar];
    Future<void> isGroup(List<String> people, List<String> senders) async {
      final files = [
        igThreadFile(people, [
          for (var i = 0; i < senders.length; i++)
            igMessage(senders[i], 1000 * (i + 1), content: 'm$i'),
        ]),
      ];
      final list = <IgConversation>[];
      final session =
          await open([...thread('g_1', files), ...otherChat()], list);
      final row = list.firstWhere((c) => c.isGroup);
      await expectLater(session.selectConversation(row.id),
          throwsFlashback(FlashbackErrorCode.groupChat));
    }

    test('three people', () => isGroup(three, three));
    test('three people of whom two write', () => isGroup(three, [sara, omar]));
    test('three people and Meta AI',
        () => isGroup([...three, 'Meta AI'], [...three, 'Meta AI']));
    test('two people and a deleted account',
        () => isGroup([sara, omar, deletedAccountName], [sara, omar]));
  });

  group('a 1:1 chat with a deleted account', () {
    test('in the list', () async {
      final list = <IgConversation>[];
      final session = await open([
        ...thread('instagramuser_7', [
          igThreadFile([
            deletedAccountName,
            omar,
          ], [
            igMessage(deletedAccountName, 1000, content: 'hello'),
            igMessage('Meta AI', 1500, content: 'hm'),
            igMessage(omar, 2000, content: 'hi'),
          ]),
        ]),
        ...otherChat(),
      ], list);
      final row = list.firstWhere((c) => c.isDeletedAccount);
      expect([row.name, row.isGroup], [deletedAccountName, false]);
      final info = await session.selectConversation(row.id);
      expect(info.participants, [deletedAccountName, omar]);
      expect(info.messages, 2);
      final r = await session.analyze(period: Period.wholeChat);
      expect(r.totalMessages.perSender, [1, 1]);
    });

    test('not in the list: the person in it who never writes', () async {
      final c = await parse([
        igThreadFile([
          sara,
          omar,
        ], [
          igMessage(deletedAccountName, 1000, content: 'hello'),
          igMessage('Meta AI', 1500, content: 'hm'),
          igMessage(omar, 2000, content: 'hi'),
        ]),
      ]);
      expect(c.meta.participants, [sara, omar]);
      expect(rows(c), [(0, 'hello'), (1, 'hi')]);
    });

    test('a list with one name and Meta AI', () async {
      final c = await parse([
        igThreadFile([
          'Meta AI',
          omar,
        ], [
          igMessage(deletedAccountName, 1000, content: 'hello'),
          igMessage('Meta AI', 1500, content: 'hm'),
          igMessage(omar, 2000, content: 'hi'),
        ]),
      ]);
      expect(c.meta.participants, [omar, deletedAccountName]);
      expect(rows(c), [(1, 'hello'), (0, 'hi')]);
    });
  });

  test('threads with the same title are told apart by their folder', () async {
    List<Map<String, Object?>> from(List<String> people, String mark) => [
          for (var i = 0; i < 6; i++)
            igMessage(people[i % people.length], 1000 * (i + 1),
                content: '$mark$i'),
        ];
    Uint8List file(List<String> people, String mark, String title) =>
        igThreadFile(people, from(people, mark), title: title);

    final list = <IgConversation>[];
    final session = await open([
      ...otherChat(),
      // Two people with the same name, and a group with that name as title.
      ...thread('sara_1', [
        file([sara, omar], 'first', sara),
      ]),
      ...thread('sara_2', [
        file([sara, omar], 'second', sara),
      ]),
      ...thread('sara_3', [
        file([sara, 'Khalid Example', omar], 'group', sara),
      ]),
    ], list);
    final same = [
      for (final c in list)
        if (c.name == sara) c,
    ];
    expect(same.length, 3);
    expect({for (final c in same) c.id}.length, 3);
    expect([for (final c in same) c.isGroup].where((g) => g).length, 1);

    final words = <String>{};
    for (final c in same) {
      if (c.isGroup) {
        await expectLater(session.selectConversation(c.id),
            throwsFlashback(FlashbackErrorCode.groupChat));
        continue;
      }
      final info = await session.selectConversation(c.id);
      expect(info.messages, 6, reason: 'not merged');
      for (final word in ['first0', 'second0']) {
        final r =
            await session.analyze(period: Period.wholeChat, customWord: word);
        if (r.customWord.total == 1) words.add(word);
      }
    }
    expect(words, {'first0', 'second0'});
  });
}
