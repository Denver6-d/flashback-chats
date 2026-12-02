import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

/// A small invented 1:1 chat (Android, English), [days] days long.
Uint8List inventedChat({int days = 12}) {
  final b = StringBuffer();
  for (var d = 1; d <= days; d++) {
    b.writeln('3/$d/26, 9:00${nnbsp}am - Sara Test: good morning Omar');
    b.writeln('3/$d/26, 9:02${nnbsp}am - Omar Test: Good Morning! lol');
    b.writeln('3/$d/26, 9:03${nnbsp}am - Sara Test: <Media omitted>');
    b.writeln('3/$d/26, 8:00${nnbsp}pm - Omar Test: see you tomorrow');
  }
  return Uint8List.fromList(utf8.encode(b.toString()));
}

/// A source that counts reads and refuses them once [closed].
class _CountingSource implements ByteSource {
  _CountingSource(this._bytes);

  final Uint8List _bytes;
  int reads = 0;
  bool closed = false;

  @override
  String get name => 'counting';

  @override
  int get length => _bytes.length;

  @override
  Future<Uint8List> read(int start, int end) async {
    if (closed) throw StateError('read after close');
    reads++;
    return Uint8List.sublistView(_bytes, start, end);
  }
}

void main() {
  late Map<String, Uint8List> verified;
  late Map<String, Uint8List> invented;

  setUpAll(() async {
    verified = await loadFixtures('whatsapp');
    invented = await loadFixtures('whatsapp_invented');
  });

  test('inspect reports names, dates and counts, never text', () async {
    final session = AnalysisSession();
    final info = await session.inspect(
      MemoryByteSource(inventedChat()),
      now: testNow,
    );
    expect(info.source, ChatSource.whatsapp);
    expect(info.participants, ['Sara Test', 'Omar Test']);
    expect(info.firstDate, '2026-03-01');
    expect(info.lastDate, '2026-03-12');
    expect(info.days, 12);
    expect(info.messages, 48);
    expect(info.platform, 'android');
    expect(info.mediaTyping, MediaTyping.none);
    expect(session.isInspected, isTrue);

    final json = jsonEncode(info.toJson());
    expect(json, isNot(contains('good morning')));
    final back = ChatInspection.fromJson(
        jsonDecode(json) as Map<String, Object?>);
    expect(back.toJson(), info.toJson());
  });

  test('the source is not touched once the text is in memory', () async {
    final source = _CountingSource(inventedChat());
    final session = AnalysisSession();
    var readsWhenLoaded = -1;
    var progressBeforeLoaded = 0;
    await session.inspect(
      source,
      now: testNow,
      onProgress: (done, total) {
        if (readsWhenLoaded < 0) progressBeforeLoaded++;
      },
      onTextInMemory: () async {
        readsWhenLoaded = source.reads;
        source.closed = true;
      },
    );
    expect(readsWhenLoaded, greaterThan(0));
    expect(progressBeforeLoaded, 0, reason: 'parsing starts after the copy');
    expect(source.reads, readsWhenLoaded);

    // Counting a word later does not need the source either.
    final result =
        await session.analyze(period: Period.wholeChat, customWord: 'morning');
    expect(result.customWord.total, 24);
    expect(source.reads, readsWhenLoaded);
  });

  test('analyze gives the same result as the stats engine', () async {
    final bytes = verified['android_ar_media.txt']!;
    final session = AnalysisSession();
    await session.inspect(MemoryByteSource(bytes), now: testNow);
    final viaSession = await session.analyze(period: Period.wholeChat);

    final chat = await parseWhatsAppChat(MemoryByteSource(bytes), now: testNow);
    final direct = analyze(chat.table, chat.meta, period: Period.wholeChat);
    expect(viaSession.toJson(), direct.toJson());
    expect(viaSession.customWord.available, isFalse);
  });

  test('the custom word is counted, and counted again when it changes',
      () async {
    final session = AnalysisSession();
    await session.inspect(MemoryByteSource(inventedChat()), now: testNow);

    final a = await session.analyze(
        period: Period.wholeChat, customWord: ' good morning ');
    expect(a.customWord.available, isTrue);
    expect(a.customWord.word, 'good morning');
    expect(a.customWord.perSender, [12, 12]);

    final b =
        await session.analyze(period: Period.lastWeek, customWord: 'tomorrow');
    expect(b.customWord.perSender, [0, 7]);
    expect(b.effectivePeriod, Period.lastWeek);

    final c = await session.analyze(period: Period.wholeChat);
    expect(c.customWord.available, isFalse);
    expect(c.customWord.total, 0);
  });

  test('a result survives the JSON trip to the UI thread', () async {
    for (final name in verified.keys.where((k) => k.endsWith('.txt'))) {
      final session = AnalysisSession();
      await session.inspect(MemoryByteSource(verified[name]!), now: testNow);
      for (final period in Period.values) {
        final result =
            await session.analyze(period: period, customWord: 'هلا');
        final wire = jsonEncode(result.toJson());
        final back = AnalysisResult.fromJson(
            jsonDecode(wire) as Map<String, Object?>);
        expect(back.toJson(), result.toJson(), reason: '$name $period');
        expect(back.cardVariant, result.cardVariant);
        expect(back.fastestReplier.available, result.fastestReplier.available);
      }
    }
    // A longer invented chat: every stat is available and non-trivial.
    final session = AnalysisSession();
    await session.inspect(MemoryByteSource(inventedChat(days: 28)),
        now: testNow);
    final result =
        await session.analyze(period: Period.wholeChat, customWord: 'morning');
    final back = AnalysisResult.fromJson(
        jsonDecode(jsonEncode(result.toJson())) as Map<String, Object?>);
    expect(back.toJson(), result.toJson());
    expect(back.totalMessages.total, 112);
    expect(back.fastestReplier.available, isTrue);
    expect(back.customWord.perSender, [28, 28]);
    expect(back.streak.days, 28);
  });

  test('a word the matcher cannot use is ignored', () async {
    final session = AnalysisSession();
    await session.inspect(MemoryByteSource(inventedChat()), now: testNow);
    for (final word in ['', '   ', '!!!', 'one two three four']) {
      final r =
          await session.analyze(period: Period.wholeChat, customWord: word);
      expect(r.customWord.available, isFalse, reason: '"$word"');
    }
  });

  test('progress: bytes while parsing, messages while counting the word',
      () async {
    final bytes = inventedChat(days: 28);
    final session = AnalysisSession();
    final parse = <List<int>>[];
    final info = await session.inspect(
      MemoryByteSource(bytes),
      now: testNow,
      onProgress: (done, total) => parse.add([done, total]),
    );
    expect(parse, isNotEmpty);
    expect(parse.last, [bytes.length, bytes.length]);

    final word = <List<int>>[];
    await session.analyze(
      period: Period.wholeChat,
      customWord: 'morning',
      onProgress: (done, total) => word.add([done, total]),
    );
    expect(word.last, [info.messages, info.messages]);
    for (final p in word) {
      expect(p[0], inInclusiveRange(0, info.messages));
      expect(p[1], info.messages);
    }

    final noWord = <List<int>>[];
    await session.analyze(
      period: Period.wholeChat,
      onProgress: (done, total) => noWord.add([done, total]),
    );
    expect(noWord, [
      [info.messages, info.messages]
    ]);
  });

  test('files the app cannot use are rejected at inspect', () async {
    final cases = {
      'android_en_group.txt': FlashbackErrorCode.groupChat,
      'android_en_group_no_system.txt': FlashbackErrorCode.groupChat,
      'android_en_one_sender.txt': FlashbackErrorCode.oneSidedChat,
    };
    for (final e in cases.entries) {
      final session = AnalysisSession();
      await expectLater(
        session.inspect(MemoryByteSource(invented[e.key]!), now: testNow),
        throwsFlashback(e.value),
        reason: e.key,
      );
      expect(session.isInspected, isFalse, reason: e.key);
    }
    await expectLater(
      AnalysisSession().inspect(
        MemoryByteSource(Uint8List.fromList(utf8.encode('just some notes\n'))),
        now: testNow,
      ),
      throwsFlashback(FlashbackErrorCode.notWhatsApp),
    );
  });

  test('analyze needs a successful inspect, and dispose forgets the chat',
      () async {
    final session = AnalysisSession();
    await expectLater(
        session.analyze(period: Period.wholeChat), throwsStateError);
    await session.inspect(MemoryByteSource(inventedChat()), now: testNow);
    session.dispose();
    expect(session.isInspected, isFalse);
    await expectLater(
        session.analyze(period: Period.wholeChat), throwsStateError);
  });

  test('a failed inspect drops the previous chat', () async {
    final session = AnalysisSession();
    await session.inspect(MemoryByteSource(inventedChat()), now: testNow);
    await expectLater(
      session.inspect(
        MemoryByteSource(invented['android_en_group.txt']!),
        now: testNow,
      ),
      throwsFlashback(FlashbackErrorCode.groupChat),
    );
    expect(session.isInspected, isFalse);
  });
}
