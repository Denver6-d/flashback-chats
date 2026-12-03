// Instagram through the real background isolate, with synthetic zips on disk.
import 'dart:io';

import 'package:flashback/platform/runner/analysis_runner.dart';
import 'package:flashback/platform/runner/isolate_runner.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../packages/flashback_core/test/support/ig_zips.dart';
import '../../packages/flashback_core/test/support/zip_builder.dart';
import 'support/fakes.dart';
import 'support/instagram_files.dart';

Matcher throwsFlashback(FlashbackErrorCode code) =>
    throwsA(isA<FlashbackException>().having((e) => e.code, 'code', code));

void main() {
  late SyntheticFiles files;
  late IsolateRunner runner;

  setUp(() {
    files = SyntheticFiles();
    runner = IsolateRunner();
  });
  tearDown(() {
    runner.dispose();
    files.dispose();
  });

  test('two parts: list, select, analyse, select another', () async {
    final parts = twoParts(files);
    final progress = <List<int>>[];
    final list = await runner.openInstagram(
      parts,
      onProgress: (d, t) => progress.add([d, t]),
    );
    expect(
      [for (final c in list) c.name],
      ['سارة مثال', 'Khalid Example', 'شلة مثال', 'Instagram User'],
    );
    expect(progress.last, [4, 4]);

    final info = await runner.selectConversation(list[0].id);
    expect(info.source, ChatSource.instagram);
    expect(info.messages, 240);
    final result = await runner.analyze(
      period: Period.wholeChat,
      customWord: 'صباح',
    );
    expect(result.cardVariant, CardVariant.instagram);
    expect(result.totalMessages.perSender, [120, 120]);
    expect(result.reels.perSender, [12, 0]);
    expect(result.customWord.total, greaterThan(0));

    await runner.selectConversation(list[3].id);
    final other = await runner.analyze(period: Period.wholeChat);
    expect(other.participants, ['Instagram User', 'Omar Example']);
  });

  test('nothing holds the parts between two commands', () async {
    final parts = twoParts(files);
    final list = await runner.openInstagram(parts);
    await runner.selectConversation(list[0].id);
    // On Windows an open file cannot be deleted.
    for (final part in parts) {
      File(part.path).deleteSync();
    }
    // The chosen chat is in memory; another one is gone with its file.
    final result = await runner.analyze(
      period: Period.wholeChat,
      customWord: 'صباح',
    );
    expect(result.totalMessages.total, 240);
    await expectLater(
      runner.selectConversation(list[1].id),
      throwsA(isA<AnalysisFailure>()),
    );
  });

  test('typed errors cross the isolate boundary', () async {
    final html = files.writeBytes(
      'html.zip',
      buildZip([
        TestZipEntry.text('$inbox/sara_1/message_1.html', '<html></html>'),
      ]).bytes,
    );
    await expectLater(
      runner.openInstagram([html]),
      throwsFlashback(FlashbackErrorCode.htmlExport),
    );
    final text = files.write('chat.zip', 'not a zip');
    await expectLater(
      runner.openInstagram([text]),
      throwsFlashback(FlashbackErrorCode.notInstagram),
    );
    final parts = twoParts(files);
    final list = await runner.openInstagram(parts);
    await expectLater(
      runner.selectConversation(list.singleWhere((c) => c.isGroup).id),
      throwsFlashback(FlashbackErrorCode.groupChat),
    );
    // One part only: the long chat misses a file.
    final one = await runner.openInstagram([parts[0]]);
    final incomplete = one.singleWhere((c) => c.isIncomplete);
    await expectLater(
      runner.selectConversation(incomplete.id),
      throwsFlashback(FlashbackErrorCode.missingPart),
    );
  });

  test('cancel while a conversation is parsed', () async {
    final list = await runner.openInstagram(twoParts(files));
    final pending = runner.selectConversation(list[0].id);
    runner.cancel();
    await expectLater(pending, throwsA(isA<AnalysisCancelled>()));
  });
}
