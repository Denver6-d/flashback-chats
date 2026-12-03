// The export: parts, conversation list, errors, and what is read.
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

  Future<IgExport> open(List<List<TestZipEntry>> parts) => IgExport.open([
        for (final part in parts) sourceOf(buildZip(part)),
      ]);

  TestZipEntry message(String folder, int n, String fixture,
          {String root = inbox}) =>
      TestZipEntry('$root/$folder/message_$n.json', fx[fixture]!);

  List<TestZipEntry> full({String root = inbox}) => [
        message('sarahsplit_1002', 1, 'split_message_1.json', root: root),
        message('sarahsplit_1002', 2, 'split_message_2.json', root: root),
        message('sarahsplit_1002', 3, 'split_message_3.json', root: root),
        message('shillaexample_1003', 1, 'group_message_1.json', root: root),
        message('sarashares_1004', 1, 'shares_message_1.json', root: root),
        message('instagramuser_1007', 1, 'deleted_message_1.json', root: root),
      ];
  const fullNames = ['Sara Example', 'سارة مثال', 'شلة مثال', 'Instagram User'];

  List<String> names(List<IgConversation> list) =>
      [for (final c in list) c.name];

  group('the conversation list', () {
    test('names, groups, deleted accounts; largest first', () async {
      final list = await (await open([
        [...igNoise(), ...full()],
      ]))
          .conversations();
      expect(names(list), fullNames);
      expect([for (final c in list) c.isGroup], [false, false, true, false]);
      expect([for (final c in list) c.isDeletedAccount],
          [false, false, false, true]);
      expect([for (final c in list) c.isIncomplete], List.filled(4, false));
      expect(
          list[1].bytes,
          fx['split_message_1.json']!.length +
              fx['split_message_2.json']!.length +
              fx['split_message_3.json']!.length);
    });

    test('the older layout, and one extra folder around it', () async {
      for (final root in [
        'messages/inbox',
        'instagram-example-2026/messages/inbox',
        'instagram-example-2026/$inbox',
      ]) {
        final list = await (await open([full(root: root)])).conversations();
        expect(names(list), fullNames, reason: root);
      }
    });

    test('two parts, in either order, and the same part twice', () async {
      final all = full();
      final part1 = [...igNoise(), all[0], all[2], all[3]];
      final part2 = [...igNoise(), all[1], all[4], all[5]];
      for (final parts in [
        [part1, part2],
        [part2, part1],
        [part1, part2, part1],
      ]) {
        final export = await open(parts);
        final list = await export.conversations();
        expect(names(list), fullNames);
        final chat = await parseInstagramThread(export.thread(list[1].id),
            localTime: localPlus3);
        expect([for (var i = 0; i < chat.table.length; i++) chat.textAt(i)],
            [for (var i = 1; i <= 11; i++) 'split $i']);
      }
    });

    test('one conversation only: the title tells whose name it is', () async {
      final list = await (await open([
        [message('x_1', 1, 'mojibake_message_1.json')],
      ]))
          .conversations();
      expect(list.single.name, 'سارة مثال');
    });

    test('no title and no known owner: both names', () async {
      final bare = utf8.encode(jsonEncode({
        'participants': [
          {'name': 'A'},
          {'name': 'B'},
        ],
        'messages': <Object?>[],
      }));
      final list = await (await open([
        [TestZipEntry('$inbox/x_1/message_1.json', bare)],
      ]))
          .conversations();
      expect(list.single.name, 'A، B');
    });

    test('odd key order, spaces, a byte-order mark, quotes in the title',
        () async {
      final odd = [
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('  { "thread_path" : "inbox/x", "title":"T \\" }]", '
            '"messages": [ {"participants": [{"name":"wrong"}], '
            '"title":"no"} ], '
            '"participants" : [ { "name" : "A" } , { "name" : "B" } ] } '),
      ];
      final list = await (await open([
        [TestZipEntry('$inbox/x_1/message_1.json', odd)],
      ]))
          .conversations();
      expect(list.single.name, 'T " }]');
    });

    test('only directories and heads are read: no media, no other file',
        () async {
      // A long thread: its large file must not be read for the list.
      final big = igThreadFile([
        'Sara Example',
        'Omar Example',
      ], [
        for (var i = 0; i < 4000; i++)
          igMessage(i.isEven ? 'Sara Example' : 'Omar Example', 1000 * i,
              content: 'message $i ${fakeMedia(40, i).join()}'),
      ]);
      final zip = buildZip([
        ...igNoise(mediaBytes: 1000000),
        TestZipEntry('$inbox/big_1/message_1.json', big),
        TestZipEntry('$inbox/big_1/photos/1.jpg', fakeMedia(200000),
            deflate: false),
        message('deleted_1007', 1, 'deleted_message_1.json'),
      ]);
      expect(zip.ranges['$inbox/big_1/message_1.json']![1] -
          zip.ranges['$inbox/big_1/message_1.json']![0], greaterThan(150000));

      final source = RecordingByteSource(MemoryByteSource(zip.bytes));
      // The data of an entry, without its 30-byte header: the zip's signature
      // is read at the very beginning, where the first header stands.
      bool touched(String name) =>
          source.touched(zip.ranges[name]![0] + 30, zip.ranges[name]![1]);

      final export = await IgExport.open([source]);
      for (final name in zip.ranges.keys) {
        expect(touched(name), isFalse,
            reason: 'opening reads the directory only: $name');
      }
      final list = await export.conversations();
      expect(names(list), ['Sara Example', 'Instagram User']);
      var read = 0;
      for (final r in source.reads) {
        read += r[1] - r[0];
      }
      expect(read, lessThan(60000), reason: 'of ${zip.bytes.length} bytes');
      for (final name in zip.ranges.keys) {
        expect(touched(name), name.startsWith(inbox) && name.endsWith('.json'),
            reason: name);
      }

      // Parsing the thread reads its message file, and nothing else.
      source.reads.clear();
      await parseInstagramThread(export.thread(list.first.id));
      for (final name in zip.ranges.keys) {
        expect(touched(name), name == '$inbox/big_1/message_1.json',
            reason: name);
      }
    });

    test('stored (not compressed) message files', () async {
      final list = await (await open([
        [
          for (final e in full()) TestZipEntry(e.name, e.data, deflate: false),
        ],
      ]))
          .conversations();
      expect(names(list), fullNames);
    });

    test('progress counts conversations', () async {
      final seen = <List<int>>[];
      await (await open([full()]))
          .conversations(onProgress: (d, t) => seen.add([d, t]));
      expect(seen, [
        for (var i = 1; i <= 4; i++) [i, 4],
      ]);
    });

    test('a conversation survives JSON', () async {
      for (final c in await (await open([full()])).conversations()) {
        final back = IgConversation.fromJson(
            jsonDecode(jsonEncode(c.toJson())) as Map<String, Object?>);
        expect(back.toJson(), c.toJson());
      }
    });
  });

  group('files the app cannot use', () {
    test('an HTML export', () async {
      await expectLater(
          open([
            [
              ...igNoise(),
              TestZipEntry(
                  '$inbox/sara_1/message_1.html', fx['html_message_1.html']!),
            ],
          ]),
          throwsFlashback(FlashbackErrorCode.htmlExport));
    });

    test('an Instagram part without any conversation', () async {
      await expectLater(open([igNoise()]),
          throwsFlashback(FlashbackErrorCode.missingPart));
      await expectLater(
          open([
            [
              TestZipEntry('$inbox/sara_1/photos/1.jpg', fakeMedia(100),
                  deflate: false),
            ],
          ]),
          throwsFlashback(FlashbackErrorCode.missingPart));
    });

    test('a gap in the numbers, a missing first file, only media', () async {
      final export = await open([
        [
          message('gap_1', 1, 'split_message_1.json'),
          message('gap_1', 3, 'split_message_3.json'),
          message('late_2', 2, 'split_message_2.json'),
          TestZipEntry('$inbox/onlymedia_3/audio/1.mp4', fakeMedia(10),
              deflate: false),
          message('whole_4', 1, 'shares_message_1.json'),
        ],
      ]);
      final list = await export.conversations();
      expect([for (final c in list) c.isIncomplete], [false, true, true, true]);
      expect(names(list),
          ['Sara Example', 'سارة مثال', 'سارة مثال', 'onlymedia']);
      for (final c in list.where((c) => c.isIncomplete)) {
        expect(() => export.thread(c.id),
            throwsFlashback(FlashbackErrorCode.missingPart));
      }
      final whole = await parseInstagramThread(export.thread(list.first.id));
      expect(whole.table.length, 21);
    });

    test('a group, when it is selected', () async {
      final export = await open([full()]);
      final group =
          (await export.conversations()).singleWhere((c) => c.isGroup);
      await expectLater(parseInstagramThread(export.thread(group.id)),
          throwsFlashback(FlashbackErrorCode.groupChat));
    });

    test('not a zip, another zip, Facebook, damaged, locked', () async {
      await expectLater(
          IgExport.open([
            MemoryByteSource(Uint8List.fromList(utf8.encode('hello there'))),
          ]),
          throwsFlashback(FlashbackErrorCode.notInstagram));
      await expectLater(
          open([
            [TestZipEntry.text('WhatsApp Chat with Omar.txt', 'x')],
          ]),
          throwsFlashback(FlashbackErrorCode.noChatInZip));
      for (final root in [
        'your_facebook_activity/messages/inbox',
        'your_activity_across_facebook/messages/inbox',
      ]) {
        await expectLater(open([full(root: root)]),
            throwsFlashback(FlashbackErrorCode.noChatInZip),
            reason: root);
      }
      final zip = buildZip(full()).bytes;
      await expectLater(
          IgExport.open([
            MemoryByteSource(Uint8List.sublistView(zip, 0, zip.length - 30)),
          ]),
          throwsFlashback(FlashbackErrorCode.corruptZip));
      await expectLater(
          open([
            [
              TestZipEntry('$inbox/x_1/message_1.json',
                  fx['deleted_message_1.json']!,
                  encryptedFlag: true),
            ],
          ]).then((e) => e.conversations()),
          throwsFlashback(FlashbackErrorCode.encryptedZip));
    });
  });

  test('two exports of the same chat together: each message once', () async {
    Uint8List file(int from, int to) => igThreadFile([
          'A',
          'B',
        ], [
          for (var i = from; i < to; i++)
            igMessage(i.isEven ? 'A' : 'B', 1000 * i, content: 'm$i'),
        ]);
    final export = await open([
      [TestZipEntry('$inbox/a_1/message_1.json', file(0, 6))],
      [TestZipEntry('$inbox/a_1/message_1.json', file(3, 9))],
    ]);
    final chat = await parseInstagramThread(export.thread(0));
    expect([for (var i = 0; i < chat.table.length; i++) chat.textAt(i)],
        [for (var i = 0; i < 9; i++) 'm$i']);
  });

  group('the session', () {
    test('list, select, analyse, select another', () async {
      final session = AnalysisSession();
      final list = await session.openInstagram([
        sourceOf(buildZip([...igNoise(), ...full()])),
      ]);
      expect(session.isInspected, isFalse);

      final progress = <List<int>>[];
      final info = await session.selectConversation(list[1].id,
          localTime: localPlus3, onProgress: (d, t) => progress.add([d, t]));
      expect(progress.last[0], progress.last[1]);
      expect(info.source, ChatSource.instagram);
      expect(info.participants, ['سارة مثال', 'Omar Example']);
      expect([info.firstDate, info.lastDate, info.days, info.messages],
          ['2026-04-01', '2026-04-03', 3, 11]);
      expect(info.mediaTyping, MediaTyping.full);
      expect(info.platform, isNull);

      final r =
          await session.analyze(period: Period.wholeChat, customWord: 'split');
      expect(r.source, ChatSource.instagram);
      expect(r.cardVariant, CardVariant.instagram);
      expect(r.customWord.perSender, [6, 5]);

      final other =
          await session.selectConversation(list[0].id, localTime: localPlus3);
      expect(other.messages, 21);
      final r2 = await session.analyze(period: Period.wholeChat);
      expect(r2.reels.perSender, [3, 4]);
      expect(r2.customWord.available, isFalse);
    });

    test('a conversation that cannot be used leaves the others usable',
        () async {
      final session = AnalysisSession();
      final list = await session.openInstagram([sourceOf(buildZip(full()))]);
      final group = list.singleWhere((c) => c.isGroup);
      await expectLater(session.selectConversation(group.id),
          throwsFlashback(FlashbackErrorCode.groupChat));
      await expectLater(
          session.analyze(period: Period.wholeChat), throwsStateError);
      await session.selectConversation(list.first.id);
      expect(session.isInspected, isTrue);
    });

    test('order of calls, and dispose forgets everything', () async {
      final session = AnalysisSession();
      await expectLater(session.selectConversation(0), throwsStateError);
      await session.openInstagram([sourceOf(buildZip(full()))]);
      await session.selectConversation(0);
      session.dispose();
      expect(session.isInspected, isFalse);
      await expectLater(session.selectConversation(0), throwsStateError);
      await expectLater(
          session.analyze(period: Period.wholeChat), throwsStateError);
    });

    test('a WhatsApp chat after an Instagram one', () async {
      final session = AnalysisSession();
      await session.openInstagram([sourceOf(buildZip(full()))]);
      await session.selectConversation(0);
      await session.inspect(
        MemoryByteSource(Uint8List.fromList(utf8.encode(
            '3/1/26, 9:00${nnbsp}am - Sara Test: hi\n'
            '3/1/26, 9:01${nnbsp}am - Omar Test: hello\n'))),
        now: testNow,
      );
      final r = await session.analyze(period: Period.wholeChat);
      expect(r.source, ChatSource.whatsapp);
    });
  });
}
