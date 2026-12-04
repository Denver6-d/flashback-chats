// Runs in a real browser: `dart test -p chrome` in packages/flashback_worker.
// The worker's code is exercised in the page (no worker is started here; the
// end-to-end tests in e2e/ run the real compiled worker).
@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:flashback_worker/blob_byte_source.dart';
import 'package:flashback_worker/protocol.dart';
import 'package:flashback_worker/worker_host.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

// The core's test helper that builds zips byte by byte (synthetic data only).
import '../../flashback_core/test/support/zip_builder.dart';

const String nnbsp = '\u{202F}';

/// An invented 1:1 chat (Android, English), four messages a day.
String inventedChat({int days = 12}) {
  final b = StringBuffer();
  for (var d = 1; d <= days; d++) {
    b
      ..writeln('3/$d/26, 9:00${nnbsp}am - Sara Test: good morning Omar 😂')
      ..writeln('3/$d/26, 9:02${nnbsp}am - Omar Test: Good Morning! lol')
      ..writeln('3/$d/26, 9:03${nnbsp}am - Sara Test: <Media omitted>')
      ..writeln('3/$d/26, 8:00${nnbsp}pm - Omar Test: see you tomorrow');
  }
  return b.toString();
}

web.File fileOf(List<int> bytes, String name) => web.File(
  [Uint8List.fromList(bytes).toJS].toJS,
  name,
  web.FilePropertyBag(type: 'application/octet-stream'),
);

/// Runs [WorkerHost] against an in-page message list.
class Harness {
  final List<Map<String, Object?>> messages = [];
  late final WorkerHost host = WorkerHost(
    (json) => messages.add(jsonDecode(json) as Map<String, Object?>),
    now: DateTime(2026, 12, 2),
  );

  List<String> get types => [for (final m in messages) m['t']! as String];
  Map<String, Object?> get last => messages.last;
}

void main() {
  test('reads only the requested range of a File', () async {
    final source = BlobByteSource(
      fileOf(List.generate(1000, (i) => i % 256), 'x'),
    );
    expect(source.length, 1000);
    final part = await source.read(10, 20);
    expect(part, List.generate(10, (i) => (10 + i) % 256));
    expect(source.bytesRead, 10);
  });

  test(
    'a zip: the index and the chat entry are read, the media are not',
    () async {
      final chat = utf8.encode(inventedChat());
      // A big "photo" that must never be read.
      final photo = List<int>.filled(3 * 1024 * 1024, 7);
      final zip = buildZip([
        TestZipEntry('IMG-20260301-WA0001.jpg', photo, deflate: false),
        TestZipEntry('WhatsApp Chat with Omar Test.txt', chat),
      ]);
      final h = Harness();
      await h.host.inspect(fileOf(zip.bytes, 'chat.zip'));

      expect(h.types.first, WorkerMessage.progress);
      expect(h.last['t'], WorkerMessage.inspected);
      final info = ChatInspection.fromJson(
        (h.last['data']! as Map).cast<String, Object?>(),
      );
      expect(info.participants, ['Sara Test', 'Omar Test']);
      expect(info.messages, 48);

      final read = h.host.lastSource!.bytesRead;
      expect(
        read,
        lessThan(photo.length ~/ 10),
        reason: 'the 3 MB photo entry is never read ($read bytes read)',
      );
      expect(
        read,
        lessThan(zip.bytes.length - zip.directoryOffset + chat.length + 4096),
      );
    },
  );

  test('a bare .txt, then two analyses without parsing again', () async {
    final h = Harness();
    await h.host.inspect(fileOf(utf8.encode(inventedChat()), 'chat.txt'));
    expect(h.last['t'], WorkerMessage.inspected);

    await h.host.command(
      jsonEncode({
        't': WorkerMessage.analyze,
        'period': 'wholeChat',
        'word': 'morning',
      }),
    );
    expect(h.last['t'], WorkerMessage.result);
    final result = AnalysisResult.fromJson(
      (h.last['data']! as Map).cast<String, Object?>(),
    );
    expect(result.totalMessages.total, 48);
    expect(result.customWord.perSender, [12, 12]);
    expect(result.laughs.perSender, [12, 12], reason: '😂 and lol');

    await h.host.command(
      jsonEncode({
        't': WorkerMessage.analyze,
        'period': 'lastWeek',
        'word': null,
      }),
    );
    final week = AnalysisResult.fromJson(
      (h.last['data']! as Map).cast<String, Object?>(),
    );
    expect(week.totalMessages.total, 28);
    expect(week.customWord.available, isFalse);
  });

  test('no chat text ever leaves the worker', () async {
    final h = Harness();
    await h.host.inspect(fileOf(utf8.encode(inventedChat()), 'chat.txt'));
    await h.host.command(
      jsonEncode({
        't': WorkerMessage.analyze,
        'period': 'wholeChat',
        'word': null,
      }),
    );
    final all = jsonEncode(h.messages);
    for (final text in ['good morning Omar', 'see you tomorrow', 'lol']) {
      expect(all, isNot(contains(text)));
    }
  });

  test('typed errors keep their code; others only their kind', () async {
    final group = StringBuffer();
    for (var d = 1; d <= 3; d++) {
      for (final name in ['Sara Test', 'Omar Test', 'Khalid Test']) {
        group
          ..writeln('4/$d/26, 9:00${nnbsp}am - $name: hello')
          ..writeln('4/$d/26, 9:05${nnbsp}am - $name: how are you');
      }
    }
    final h = Harness();
    await h.host.inspect(fileOf(utf8.encode(group.toString()), 'chat.txt'));
    expect(h.last, {'t': 'error', 'code': 'groupChat', 'detail': null});

    await h.host.inspect(fileOf(utf8.encode('shopping list\nmilk\n'), 'a.txt'));
    expect(h.last['code'], 'notWhatsApp');

    await h.host.inspect(
      fileOf([0x50, 0x4B, 0x03, 0x04, ...List.filled(64, 1)], 'b.zip'),
    );
    expect(h.last['code'], 'corruptZip');

    // analyze before a successful inspect: a StateError, reported by kind.
    final fresh = Harness();
    await fresh.host.command(
      jsonEncode({
        't': WorkerMessage.analyze,
        'period': 'wholeChat',
        'word': null,
      }),
    );
    expect(fresh.last, {'t': 'error', 'code': null, 'detail': 'StateError'});
  });

  test('reset forgets the chat; the same worker then serves the next one', () async {
    final h = Harness();
    await h.host.inspect(fileOf(utf8.encode(inventedChat()), 'a.txt'));
    expect(h.last['t'], WorkerMessage.inspected);
    expect(h.host.lastSource, isNotNull);

    final before = h.messages.length;
    await h.host.command(jsonEncode({'t': WorkerMessage.reset}));
    expect(h.messages.length, before, reason: 'reset answers nothing');
    expect(h.host.lastSources, isEmpty, reason: 'the file is let go');

    // The chat is gone: analyze fails as on a fresh worker.
    await h.host.command(
      jsonEncode({'t': WorkerMessage.analyze, 'period': 'wholeChat', 'word': null}),
    );
    expect(h.last, {'t': 'error', 'code': null, 'detail': 'StateError'});

    // The next chat is analysed alone.
    await h.host.inspect(fileOf(utf8.encode(inventedChat(days: 3)), 'b.txt'));
    await h.host.command(
      jsonEncode({'t': WorkerMessage.analyze, 'period': 'wholeChat', 'word': null}),
    );
    final result = AnalysisResult.fromJson(
      (h.last['data']! as Map).cast<String, Object?>(),
    );
    expect(result.totalMessages.total, 12);
  });

  test('ready is the first message of a worker', () {
    final h = Harness();
    h.host.sendReady();
    expect(h.types, [WorkerMessage.ready]);
    expect(workerReadyTimeout, const Duration(seconds: 5));
    expect(workerScriptUrl, 'flashback_worker.js');
  });
}
