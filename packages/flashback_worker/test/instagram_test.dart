// The worker's Instagram messages, in a real browser: `dart test -p chrome`.
@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:flashback_worker/protocol.dart';
import 'package:flashback_worker/worker_host.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

// The core's helpers that build zips byte by byte (synthetic data only).
import '../../flashback_core/test/support/ig_zips.dart';
import '../../flashback_core/test/support/zip_builder.dart';

web.File fileOf(List<int> bytes, String name) => web.File(
  [Uint8List.fromList(bytes).toJS].toJS,
  name,
  web.FilePropertyBag(type: 'application/zip'),
);

class Harness {
  final List<Map<String, Object?>> messages = [];
  late final WorkerHost host = WorkerHost(
    (json) => messages.add(jsonDecode(json) as Map<String, Object?>),
    now: DateTime(2026, 12, 2),
    localTime: localPlus3,
  );

  Map<String, Object?> get last => messages.last;
  Map<String, Object?> get data =>
      (last['data']! as Map).cast<String, Object?>();

  List<IgConversation> get conversations => [
    for (final c in data['list']! as List)
      IgConversation.fromJson((c as Map).cast<String, Object?>()),
  ];

  Future<void> select(int id) =>
      host.command(jsonEncode({'t': WorkerMessage.select, 'id': id}));

  Future<void> analyze({String? word}) => host.command(
    jsonEncode({
      't': WorkerMessage.analyze,
      'period': 'wholeChat',
      'word': word,
    }),
  );
}

int _t(int minute) =>
    DateTime.utc(2026, 3, 2, 10, minute).millisecondsSinceEpoch;

Uint8List _sara(int from, int to) => igThreadFile(
  ['سارة مثال', 'Omar Example'],
  [
    for (var i = from; i < to; i++)
      igMessage(
        i.isEven ? 'سارة مثال' : 'Omar Example',
        _t(i),
        content: 'secret words ههههه',
        extra: i == 2
            ? {
                'share': {'link': 'https://www.instagram.com/reel/SYNTH/'},
              }
            : const {},
      ),
  ],
);

Uint8List _group() => igThreadFile(
  ['A', 'B', 'Omar Example'],
  [igMessage('A', _t(0), content: 'hi')],
  title: 'شلة',
);

void main() {
  test('two parts: list, select, analyse; media is never read', () async {
    const media = 3 * 1024 * 1024;
    final part1 = buildZip([
      ...igNoise(mediaBytes: media),
      TestZipEntry('$inbox/sara_1/message_1.json', _sara(4, 8)),
      TestZipEntry(
        '$inbox/sara_1/photos/1.jpg',
        fakeMedia(media),
        deflate: false,
      ),
    ]);
    final part2 = buildZip([
      TestZipEntry('media/x.mp4', fakeMedia(media, 9), deflate: false),
      TestZipEntry('$inbox/sara_1/message_2.json', _sara(0, 4)),
      TestZipEntry('$inbox/group_2/message_1.json', _group()),
    ]);
    final h = Harness();
    await h.host.openInstagram([
      fileOf(part1.bytes, 'instagram-1.zip'),
      fileOf(part2.bytes, 'instagram-2.zip'),
    ]);
    expect(h.last['t'], WorkerMessage.conversations);
    expect([for (final c in h.conversations) c.name], ['سارة مثال', 'شلة']);
    expect([for (final c in h.conversations) c.isGroup], [false, true]);

    final ids = [for (final c in h.conversations) c.id];
    await h.select(ids[0]);
    expect(h.last['t'], WorkerMessage.inspected);
    final info = ChatInspection.fromJson(h.data);
    expect(info.source, ChatSource.instagram);
    expect(info.participants, ['سارة مثال', 'Omar Example']);
    expect(info.messages, 8);

    await h.analyze(word: 'secret');
    final result = AnalysisResult.fromJson(h.data);
    expect(result.totalMessages.perSender, [4, 4]);
    expect(result.reels.perSender, [1, 0]);
    expect(result.customWord.perSender, [4, 4]);

    var read = 0;
    for (final source in h.host.lastSources) {
      read += source.bytesRead;
    }
    expect(
      read,
      lessThan(40000),
      reason: 'of ${part1.bytes.length + part2.bytes.length} bytes',
    );

    // Names cross, text never does.
    expect(jsonEncode(h.messages), isNot(contains('secret words')));

    // The group is refused; the open export stays usable.
    await h.select(ids[1]);
    expect(h.last, {'t': 'error', 'code': 'groupChat', 'detail': null});
    await h.select(ids[0]);
    expect(h.last['t'], WorkerMessage.inspected);
  });

  test('reset closes the open export and forgets the conversation', () async {
    final h = Harness();
    await h.host.openInstagram([
      fileOf(
        buildZip([TestZipEntry('$inbox/sara_1/message_1.json', _sara(0, 8))])
            .bytes,
        'instagram.zip',
      ),
    ]);
    final id = h.conversations.single.id;
    await h.select(id);
    expect(h.last['t'], WorkerMessage.inspected);

    await h.host.command(jsonEncode({'t': WorkerMessage.reset}));
    expect(h.last['t'], WorkerMessage.inspected, reason: 'no answer to reset');
    expect(h.host.lastSources, isEmpty, reason: 'the files are let go');

    await h.analyze();
    expect(h.last, {'t': 'error', 'code': null, 'detail': 'StateError'});
    await h.select(id);
    expect(h.last, {'t': 'error', 'code': null, 'detail': 'StateError'});
  });

  test('typed errors keep their code', () async {
    final h = Harness();
    await h.host.openInstagram([
      fileOf(
        buildZip([
          TestZipEntry.text('$inbox/sara_1/message_1.html', '<html></html>'),
        ]).bytes,
        'x.zip',
      ),
    ]);
    expect(h.last['code'], 'htmlExport');

    await h.host.openInstagram([
      fileOf(buildZip(igNoise()).bytes, 'instagram-1.zip'),
    ]);
    expect(h.last['code'], 'missingPart');

    await h.host.openInstagram([
      fileOf(
        buildZip([
          TestZipEntry('$inbox/sara_1/message_1.json', _sara(4, 8)),
          TestZipEntry('$inbox/sara_1/message_3.json', _sara(0, 2)),
        ]).bytes,
        'x.zip',
      ),
    ]);
    expect(h.conversations.single.isIncomplete, isTrue);
    await h.select(h.conversations.single.id);
    expect(h.last['code'], 'missingPart');

    await h.host.openInstagram([fileOf(utf8.encode('hello'), 'x.zip')]);
    expect(h.last['code'], 'notInstagram');
    await h.select(0);
    expect(h.last, {'t': 'error', 'code': null, 'detail': 'StateError'});
  });
}
