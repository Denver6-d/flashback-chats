// Invented fixtures (test/fixtures/whatsapp_invented): formats not yet
// verified on a phone, and rejection / robustness cases.
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  late Map<String, Uint8List> fx;

  setUpAll(() async {
    fx = await loadFixtures('whatsapp_invented');
  });

  test('iPhone English, 12-hour, with <attached: …>', () async {
    final p = await parseBytes(fx['ios_en_media_12h.txt']!);
    final meta = p.chat.meta;
    expect(meta.participants, ['Sara Test', 'Omar Test']);
    expect(meta.platform, 'iphone');
    expect(meta.systemLines, 1, reason: 'the encryption notice has a sender');
    expect(meta.dateOrder, DateOrder.monthDayYear);
    expect(meta.warnings, isNot(contains(ChatWarning.dateOrderAmbiguous)),
        reason: 'two consecutive days: the shorter span wins');
    expect(meta.mediaTyping, MediaTyping.full);

    expect(p.kinds, [
      MessageKind.text,
      MessageKind.text,
      MessageKind.photo,
      MessageKind.sticker,
      MessageKind.voice,
      MessageKind.video,
      MessageKind.gif,
      MessageKind.document,
      MessageKind.photo,
      MessageKind.text,
      MessageKind.text,
      MessageKind.text,
      MessageKind.call,
    ]);
    expect(p.senders, [0, 1, 1, 0, 0, 1, 1, 1, 0, 0, 1, 0, 0]);
    expect(p.rows[0].tMs, at(2026, 1, 5, 21, 7, 20));
    expect(p.rows[9].tMs, at(2026, 1, 5, 23, 59, 59));
    expect(p.rows[10].tMs, at(2026, 1, 6, 0, 0, 5), reason: '12:00:05 AM');
    expect(p.rows[11].tMs, at(2026, 1, 6, 12, 30, 0), reason: '12:30:00 PM');
    expect(p.rows[11].text, 'noon', reason: 'edit marker stripped');
    expect(p.rows[1].text, 'hello lol');
  });

  test('Android 24-hour, day-first with a 4-digit year', () async {
    final p = await parseBytes(fx['android_en_24h.txt']!);
    final meta = p.chat.meta;
    expect(meta.participants, ['Sara Test', 'Omar Test']);
    expect(meta.dateOrder, DateOrder.dayMonthYear);
    expect(meta.warnings, isNot(contains(ChatWarning.dateOrderAmbiguous)));
    expect(p.chat.format.twelveHour, isFalse);
    expect(p.kinds, [
      MessageKind.text,
      MessageKind.text,
      MessageKind.text,
      MessageKind.mediaUnknown,
      MessageKind.audioFile,
    ]);
    expect(p.times, [
      at(2026, 1, 5, 21, 7),
      at(2026, 1, 5, 21, 8),
      at(2026, 1, 13, 0, 5),
      at(2026, 1, 13, 13, 30),
      at(2026, 1, 14, 9, 0),
    ]);
    expect(meta.mediaTyping, MediaTyping.partial);
  });

  test('a three-person group is rejected', () async {
    await expectLater(parseBytes(fx['android_en_group.txt']!),
        throwsFlashback(FlashbackErrorCode.groupChat));
  });

  test('a three-person chat over several days, no system line, is rejected',
      () async {
    await expectLater(parseBytes(fx['android_en_group_no_system.txt']!),
        throwsFlashback(FlashbackErrorCode.groupChat));
  });

  test('a 1:1 chat with a pasted block from a third person is accepted',
      () async {
    final p = await parseBytes(fx['android_en_pasted_third_person.txt']!);
    final meta = p.chat.meta;
    expect(meta.participants, ['Sara Test', 'Omar Test']);
    expect(meta.pastedLines, 4);
    expect(meta.demotedHeaders, 4);
    expect(meta.warnings, contains(ChatWarning.pastedLines));
    expect(meta.warnings, isNot(contains(ChatWarning.demotedHeaders)),
        reason: 'all demoted lines are the pasted third-person block');
    expect(p.senders, [0, 1, 0, 1, 0]);
    expect(p.rows[0].text.split('\n'), [
      'look what my cousin wrote in the family group:',
      '3/14/26, 7:10${nnbsp}pm - Khalid Test: who is bringing the cake',
      '3/14/26, 7:11${nnbsp}pm - Khalid Test: I can bring juice',
      '3/14/26, 7:12${nnbsp}pm - Khalid Test: and the chairs',
      '3/14/26, 7:15${nnbsp}pm - Khalid Test: see you all at 9',
    ]);
    expect(p.times, [
      at(2026, 3, 14, 20, 0),
      at(2026, 3, 14, 20, 5),
      at(2026, 3, 14, 20, 6),
      at(2026, 3, 15, 9, 0),
      at(2026, 3, 15, 9, 2),
    ]);
  });

  test('a chat where only one person wrote is rejected', () async {
    await expectLater(parseBytes(fx['android_en_one_sender.txt']!),
        throwsFlashback(FlashbackErrorCode.oneSidedChat));
  });

  test('pasted headers inside a message stay message text', () async {
    final p = await parseBytes(fx['android_en_pasted_header.txt']!);
    final meta = p.chat.meta;
    expect(meta.participants, ['Sara Test', 'Omar Test'],
        reason: 'the pasted "Khalid Test" is not a participant');
    expect(meta.demotedHeaders, 3);
    expect(meta.warnings, contains(ChatWarning.demotedHeaders));
    expect(meta.dateOrder, DateOrder.monthDayYear);

    expect(p.rows, hasLength(5));
    expect(p.senders, [0, 1, 1, 0, 1]);
    expect(p.rows[0].text.split('\n'), [
      'look what he wrote back then:',
      '1/2/26, 5:00${nnbsp}pm - Khalid Test: old pasted line',
      '1/2/26, 5:01${nnbsp}pm - Sara Test: old pasted reply',
    ]);
    expect(p.rows[2].text.split('\n'), [
      'and this one is from the future:',
      '12/25/26, 9:00${nnbsp}pm - Omar Test: merry pasted christmas',
    ]);
    expect(p.times, [
      at(2026, 3, 14, 20, 0),
      at(2026, 3, 14, 20, 1),
      at(2026, 3, 14, 20, 2),
      at(2026, 3, 15, 9, 0),
      at(2026, 3, 15, 9, 5),
    ], reason: 'a future-dated pasted line must not swallow later messages');
  });

  test('day/month ambiguity is settled by the backwards-jump score', () async {
    final p = await parseBytes(fx['android_en_ambiguous_scored.txt']!);
    final meta = p.chat.meta;
    expect(meta.dateOrder, DateOrder.monthDayYear);
    expect(meta.warnings, isNot(contains(ChatWarning.dateOrderAmbiguous)));
    expect(p.times, [
      at(2026, 1, 11, 9, 0),
      at(2026, 1, 12, 9, 0),
      at(2026, 2, 1, 9, 0),
      at(2026, 2, 2, 9, 0),
    ]);
  });
}
