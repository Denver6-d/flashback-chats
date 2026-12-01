// WhatsApp export input: a zip on both platforms, or a bare .txt.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';
import '../support/zip_builder.dart';

const _chat = '1/13/26, 10:00 - A: hi\n1/13/26, 10:01 - B: hello\n';

Future<WhatsAppChat> _parse(ByteSource s) =>
    parseWhatsAppExport(s, now: testNow);

void main() {
  late Map<String, Uint8List> fx;

  setUpAll(() async {
    fx = await loadFixtures('whatsapp');
  });

  test('Android-style zip: chat text, a contact card and media', () async {
    // Media first and large, so nothing but the directory sits near the end.
    final zip = buildZip([
      TestZipEntry('VID-20261201-WA0004.mp4', fakeMedia(200000), deflate: false),
      TestZipEntry('IMG-20261128-WA0004.jpg', fakeMedia(90000, 3), deflate: false),
      TestZipEntry('PTT-20261201-WA0002.opus', fakeMedia(30000, 5)),
      TestZipEntry('خالد.vcf', utf8.encode('BEGIN:VCARD\nEND:VCARD\n')),
      TestZipEntry('WhatsApp Chat with سارة.txt', fx['android_en_media.txt']!),
    ]);
    final source = RecordingByteSource(MemoryByteSource(zip.bytes));
    final chat = await _parse(source);

    expect(chat.meta.participants, ['Omar', 'سارة']);
    expect(chat.table.length, 21);
    expect(chat.meta.mediaTyping, MediaTyping.full);

    // Privacy: apart from the 4-byte zip signature at the very start, every
    // read is inside the chat entry or the directory at the end. No byte of
    // any media file or contact card is ever read.
    final chatRange = zip.ranges['WhatsApp Chat with سارة.txt']!;
    for (final r in source.reads) {
      final isSignature = r[0] == 0 && r[1] == 4;
      final inChat = r[0] >= chatRange[0] && r[1] <= chatRange[1];
      final inDirectory = r[0] >= zip.directoryOffset;
      expect(isSignature || inChat || inDirectory, isTrue,
          reason: 'unexpected read of bytes ${r[0]}..${r[1]}');
    }
    for (final name in zip.ranges.keys) {
      if (name.startsWith('WhatsApp Chat with')) continue;
      final r = zip.ranges[name]!;
      expect(source.touched(r[0] + 4, r[1]), isFalse,
          reason: '$name must never be read');
    }
    expect(source.touched(chatRange[0], chatRange[1]), isTrue);
  });

  test('Android Arabic zip: the chat file name starts with RLM', () async {
    const name = '\u{200F}دردشة في واتساب مع سارة.txt';
    final zip = buildZip([
      TestZipEntry('خالد.vcf', utf8.encode('BEGIN:VCARD\nEND:VCARD\n')),
      TestZipEntry(name, fx['android_ar_nomedia.txt']!),
    ]);
    final chat = await _parse(MemoryByteSource(zip.bytes));
    expect(chat.table.length, 20);
    expect(chat.meta.dateOrder, DateOrder.dayMonthYear);
    expect(chat.meta.mediaTyping, MediaTyping.none);
  });

  test('iPhone-style zip: _chat.txt wins over other text files', () async {
    final zip = buildZip([
      TestZipEntry('_chat.txt', fx['ios_ar_nomedia.txt']!),
      TestZipEntry.text('notes.txt', 'a text file someone sent'),
      TestZipEntry('00000012-PHOTO-2026-12-01-21-01-08.jpg', fakeMedia(5000),
          deflate: false),
    ]);
    final source = RecordingByteSource(MemoryByteSource(zip.bytes));
    final chat = await _parse(source);
    expect(chat.meta.platform, 'iphone');
    expect(chat.table.length, 21);
    for (final name in ['notes.txt', '00000012-PHOTO-2026-12-01-21-01-08.jpg']) {
      final r = zip.ranges[name]!;
      expect(source.touched(r[0], r[1]), isFalse, reason: name);
    }
  });

  test('the Android chat name wins over a text file sent as a document',
      () async {
    final zip = buildZip([
      TestZipEntry.text('shopping list.txt', 'milk\nbread\n'),
      TestZipEntry.text('WhatsApp Chat with B.txt', _chat),
    ]);
    final chat = await _parse(MemoryByteSource(zip.bytes));
    expect(chat.meta.participants, ['A', 'B']);
  });

  test('otherwise the only .txt in the zip is the chat', () async {
    final zip = buildZip([
      TestZipEntry('photo.jpg', fakeMedia(100), deflate: false),
      TestZipEntry.text('renamed by the user.TXT', _chat),
    ]);
    final chat = await _parse(MemoryByteSource(zip.bytes));
    expect(chat.table.length, 2);
  });

  test('stored (uncompressed) chat entry and a zip64 export', () async {
    final stored = buildZip([TestZipEntry.text('_chat.txt', _chat, deflate: false)]);
    expect((await _parse(MemoryByteSource(stored.bytes))).table.length, 2);
    final z64 = buildZip([TestZipEntry.text('_chat.txt', _chat)], zip64: true);
    expect((await _parse(MemoryByteSource(z64.bytes))).table.length, 2);
  });

  test('a bare .txt is accepted as it is', () async {
    final source = MemoryByteSource(fx['android_ar_media.txt']!);
    expect(await openWhatsAppExport(source), same(source));
    expect((await _parse(source)).table.length, 20);
  });

  group('friendly typed errors', () {
    test('no chat inside', () async {
      final zip = buildZip([
        TestZipEntry('photo.jpg', fakeMedia(100), deflate: false),
        TestZipEntry('خالد.vcf', utf8.encode('BEGIN:VCARD')),
      ]);
      await expectLater(_parse(MemoryByteSource(zip.bytes)),
          throwsFlashback(FlashbackErrorCode.noChatInZip));
    });

    test('an empty zip', () async {
      final zip = buildZip(const []);
      await expectLater(_parse(MemoryByteSource(zip.bytes)),
          throwsFlashback(FlashbackErrorCode.noChatInZip));
    });

    test('several text files and none is recognisable', () async {
      final zip = buildZip([
        TestZipEntry.text('one.txt', _chat),
        TestZipEntry.text('two.txt', _chat),
      ]);
      await expectLater(_parse(MemoryByteSource(zip.bytes)),
          throwsFlashback(FlashbackErrorCode.ambiguousChatInZip));
    });

    test('corrupt zip', () async {
      final zip = buildZip([TestZipEntry.text('_chat.txt', _chat)]);
      final cut = Uint8List.sublistView(zip.bytes, 0, zip.bytes.length - 25);
      await expectLater(_parse(MemoryByteSource(cut)),
          throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('encrypted zip', () async {
      final zip = buildZip([
        TestZipEntry('_chat.txt', utf8.encode(_chat), encryptedFlag: true),
      ]);
      await expectLater(_parse(MemoryByteSource(zip.bytes)),
          throwsFlashback(FlashbackErrorCode.encryptedZip));
    });

    test('a zip whose text file is not a WhatsApp chat', () async {
      final zip = buildZip([TestZipEntry.text('readme.txt', 'just a note\n')]);
      await expectLater(_parse(MemoryByteSource(zip.bytes)),
          throwsFlashback(FlashbackErrorCode.notWhatsApp));
    });

    test('macOS resource-fork entries are ignored', () async {
      final zip = buildZip([
        TestZipEntry.text('__MACOSX/._chat.txt', 'junk'),
        TestZipEntry.text('._chat.txt', 'junk'),
        TestZipEntry.text('_chat.txt', _chat),
      ]);
      expect((await _parse(MemoryByteSource(zip.bytes))).table.length, 2);
    });
  });

  test('findWhatsAppChatEntry prefers the root when names repeat', () async {
    final zip = buildZip([
      TestZipEntry.text('backup/_chat.txt', 'old copy'),
      TestZipEntry.text('_chat.txt', _chat),
    ]);
    final index = await ZipIndex.read(MemoryByteSource(zip.bytes));
    expect(findWhatsAppChatEntry(index.entries).name, '_chat.txt');
  });
}
