// The real background-isolate runner, with synthetic files on disk.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flashback/platform/picker/picker_io.dart';
import 'package:flashback/platform/picker/source_picker.dart';
import 'package:flashback/platform/runner/analysis_runner.dart';
import 'package:flashback/platform/runner/isolate_runner.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

Matcher throwsFlashback(FlashbackErrorCode code) =>
    throwsA(isA<FlashbackException>().having((e) => e.code, 'code', code));

void main() {
  late SyntheticFiles files;

  setUp(() => files = SyntheticFiles());
  tearDown(() => files.dispose());

  test('inspects and analyses a file in a background isolate', () async {
    final file = files.write('chat.txt', inventedChat());
    final runner = IsolateRunner();
    addTearDown(runner.dispose);

    final parsed = <List<int>>[];
    final info = await runner.inspect(
      file.path,
      onProgress: (done, total) => parsed.add([done, total]),
    );
    expect(info.participants, ['Sara Test', 'Omar Test']);
    expect(info.messages, 48);
    expect(info.firstDate, '2026-03-01');
    expect(info.lastDate, '2026-03-12');
    expect(parsed, isNotEmpty);
    expect(parsed.last[0], parsed.last[1], reason: 'all bytes parsed');

    // The chat text is in the isolate's memory: the file can go now.
    File(file.path).deleteSync();

    final counted = <List<int>>[];
    final result = await runner.analyze(
      period: Period.wholeChat,
      customWord: 'good morning',
      onProgress: (done, total) => counted.add([done, total]),
    );
    expect(result.participants, ['Sara Test', 'Omar Test']);
    expect(result.totalMessages.total, 48);
    expect(result.totalMessages.perSender, [24, 24]);
    expect(result.customWord.perSender, [12, 12]);
    expect(result.laughs.perSender, [0, 12]);
    expect(result.cardVariant, CardVariant.untyped);
    expect(counted.last, [48, 48]);

    // The same numbers as the session run directly.
    final session = AnalysisSession();
    await session.inspect(
      MemoryByteSource(Uint8List.fromList(utf8.encode(inventedChat()))),
    );
    final direct = await session.analyze(
      period: Period.wholeChat,
      customWord: 'good morning',
    );
    expect(result.toJson(), direct.toJson());

    // A second analysis with other settings reuses the parsed chat.
    final week = await runner.analyze(period: Period.lastWeek);
    expect(week.totalMessages.total, 28);
    expect(week.customWord.available, isFalse);
  });

  test('typed errors cross the isolate boundary with their code', () async {
    final cases = {
      inventedGroupChat(): FlashbackErrorCode.groupChat,
      inventedOneSidedChat(): FlashbackErrorCode.oneSidedChat,
      inventedHijriChat(): FlashbackErrorCode.nonGregorianCalendar,
      'shopping list\nmilk\n': FlashbackErrorCode.notWhatsApp,
    };
    for (final e in cases.entries) {
      final runner = IsolateRunner();
      await expectLater(
        runner.inspect(files.write('chat.txt', e.key).path),
        throwsFlashback(e.value),
        reason: e.value.name,
      );
      runner.dispose();
    }
  });

  test('a damaged zip is reported as a zip error', () async {
    final bytes = Uint8List.fromList([
      0x50,
      0x4B,
      0x03,
      0x04,
      ...List<int>.filled(200, 0x41),
    ]);
    final runner = IsolateRunner();
    addTearDown(runner.dispose);
    await expectLater(
      runner.inspect(files.writeBytes('chat.zip', bytes).path),
      throwsFlashback(FlashbackErrorCode.corruptZip),
    );
  });

  test(
    'other failures carry only the kind of failure, never file content',
    () async {
      final runner = IsolateRunner();
      addTearDown(runner.dispose);
      final missing = '${files.root.path}/no-such-file.txt';
      await expectLater(
        runner.inspect(missing),
        throwsA(
          isA<AnalysisFailure>().having(
            (e) => e.detail,
            'detail',
            'PathNotFoundException',
          ),
        ),
      );
      // The runner survives a failed inspect and can take another file.
      final info = await runner.inspect(
        files.write('chat.txt', inventedChat()).path,
      );
      expect(info.messages, 48);
    },
  );

  test('analyze before inspect fails without crashing the isolate', () async {
    final runner = IsolateRunner();
    addTearDown(runner.dispose);
    await expectLater(
      runner.analyze(period: Period.wholeChat),
      throwsA(isA<AnalysisFailure>()),
    );
  });

  test('cancel before the isolate has started', () async {
    final runner = IsolateRunner();
    final pending = runner.inspect(
      files.write('chat.txt', inventedChat()).path,
    );
    runner.cancel();
    await expectLater(pending, throwsA(isA<AnalysisCancelled>()));
    await expectLater(
      runner.analyze(period: Period.wholeChat),
      throwsA(isA<AnalysisCancelled>()),
      reason: 'a cancelled runner cannot be used again',
    );
  });

  test('cancel while a large file is being parsed', () async {
    final file = files.write('chat.txt', inventedChat(days: 28) * 400);
    expect(File(file.path).lengthSync(), greaterThan(2 * 1024 * 1024));
    final runner = IsolateRunner();
    var events = 0;
    final pending = runner.inspect(
      file.path,
      onProgress: (done, total) {
        events++;
        runner.cancel();
      },
    );
    await expectLater(pending, throwsA(isA<AnalysisCancelled>()));
    expect(events, 1, reason: 'no progress is delivered after the cancel');
    // The isolate closed the file before parsing, so it can be deleted now.
    File(file.path).deleteSync();
    expect(File(file.path).existsSync(), isFalse);
  });

  group('picker cache copies', () {
    test('only the Android picker cache is ever deleted', () {
      const android =
          '/data/user/0/io.github.denver6d.flashback/cache/'
          'file_picker/1764633600000/WhatsApp Chat with Omar Test.zip';
      expect(isPickerCacheCopy(android, android: true), isTrue);
      expect(isPickerCacheCopy(android, android: false), isFalse);
      expect(
        isPickerCacheCopy(
          '/storage/emulated/0/Download/chat.zip',
          android: true,
        ),
        isFalse,
      );
      expect(
        isPickerCacheCopy(
          r'C:\Users\someone\Downloads\chat.zip',
          android: false,
        ),
        isFalse,
      );
    });

    test('discard leaves a file outside the cache alone', () async {
      // On this desktop test machine the picker would return the user's own
      // file, which must never be deleted.
      final file = files.write('chat.txt', inventedChat());
      await const FilePickerSource().discard(
        PickedFile(name: file.name, path: file.path),
      );
      expect(File(file.path).existsSync(), isTrue);
    });
  });
}
