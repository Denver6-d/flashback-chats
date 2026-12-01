import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show Archive, ArchiveFile, ZipEncoder;
import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';
import '../support/zip_builder.dart';

Future<Uint8List> _all(ByteSource s) => s.read(0, s.length);

void main() {
  final hello = utf8.encode('hello zip, hello zip, hello zip\n' * 20);

  test('lists entries and reads stored and deflated data', () async {
    final zip = buildZip([
      TestZipEntry('a.txt', hello),
      TestZipEntry('b.bin', fakeMedia(500), deflate: false),
      TestZipEntry('dir/', const [], deflate: false),
      TestZipEntry('dir/خالد.vcf', utf8.encode('BEGIN:VCARD')),
    ]);
    final index = await ZipIndex.read(MemoryByteSource(zip.bytes));
    expect(index.entries.map((e) => e.name),
        ['a.txt', 'b.bin', 'dir/', 'dir/خالد.vcf']);
    expect(index.entries[2].isDirectory, isTrue);
    expect(index.entries[3].baseName, 'خالد.vcf');
    expect(index.entries[0].method, 8);
    expect(index.entries[0].uncompressedSize, hello.length);
    expect(index.entries[0].compressedSize, lessThan(hello.length));

    expect(await _all(await index.open(index.entries[0])), hello);
    final stored = await index.open(index.entries[1]);
    expect(stored, isA<SliceByteSource>(),
        reason: 'a stored entry is a window, not a copy');
    expect(await _all(stored), fakeMedia(500));
  });

  test('looksLikeZip', () async {
    final zip = buildZip([TestZipEntry('a.txt', hello)]);
    expect(await ZipIndex.looksLikeZip(MemoryByteSource(zip.bytes)), isTrue);
    expect(
        await ZipIndex.looksLikeZip(
            MemoryByteSource(Uint8List.fromList(utf8.encode('12/1/26, 9:00')))),
        isFalse);
    expect(await ZipIndex.looksLikeZip(MemoryByteSource(Uint8List(0))), isFalse);
  });

  test('zip64 records are honoured', () async {
    final zip = buildZip([
      TestZipEntry('a.txt', hello),
      TestZipEntry('b.bin', fakeMedia(300), deflate: false),
    ], zip64: true);
    final index = await ZipIndex.read(MemoryByteSource(zip.bytes));
    expect(index.entries, hasLength(2));
    expect(index.entries[0].uncompressedSize, hello.length);
    expect(index.entries[1].localHeaderOffset, zip.ranges['b.bin']![0]);
    expect(await _all(await index.open(index.entries[0])), hello);
    expect(await _all(await index.open(index.entries[1])), fakeMedia(300));
  });

  test('a zip comment is tolerated', () async {
    final zip = buildZip([TestZipEntry('a.txt', hello)],
        comment: 'exported by a test');
    final index = await ZipIndex.read(MemoryByteSource(zip.bytes));
    expect(await _all(await index.open(index.entries.single)), hello);
  });

  test('reads a zip written by package:archive', () async {
    final archive = Archive()
      ..add(ArchiveFile.bytes('_chat.txt', hello))
      ..add(ArchiveFile.bytes('photo.jpg', fakeMedia(2000)));
    final bytes = ZipEncoder().encodeBytes(archive);
    final index = await ZipIndex.read(MemoryByteSource(bytes));
    expect(index.entries.map((e) => e.name), ['_chat.txt', 'photo.jpg']);
    expect(await _all(await index.open(index.entries[0])), hello);
    expect(await _all(await index.open(index.entries[1])), fakeMedia(2000));
  });

  test('a directory with many entries', () async {
    final zip = buildZip([
      for (var i = 0; i < 1500; i++)
        TestZipEntry('IMG-20260113-WA${i.toString().padLeft(4, '0')}.jpg',
            [i & 0xFF, 1, 2, 3],
            deflate: false),
      TestZipEntry('_chat.txt', hello),
    ]);
    final index = await ZipIndex.read(MemoryByteSource(zip.bytes));
    expect(index.entries, hasLength(1501));
    expect(await _all(await index.open(index.entries.last)), hello);
  });

  test('names that are not UTF-8 fall back to Latin-1', () async {
    final zip = buildZip([
      TestZipEntry('x', hello, utf8Flag: false, nameBytes: [0x63, 0x61, 0x66, 0xE9]),
    ]);
    final index = await ZipIndex.read(MemoryByteSource(zip.bytes));
    expect(index.entries.single.name, 'café');
  });

  group('damaged or unsupported zips give typed errors', () {
    final good = buildZip([
      TestZipEntry('a.txt', hello),
      TestZipEntry('b.bin', fakeMedia(400), deflate: false),
    ]);

    Future<ZipIndex> read(Uint8List bytes) =>
        ZipIndex.read(MemoryByteSource(bytes));

    test('truncated: the end record is gone', () async {
      final cut = Uint8List.sublistView(good.bytes, 0, good.bytes.length - 30);
      await expectLater(read(cut), throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('too short to be a zip', () async {
      await expectLater(read(Uint8List.fromList([0x50, 0x4B, 3, 4, 0, 0])),
          throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('central directory offset points outside the file', () async {
      final bad = Uint8List.fromList(good.bytes);
      final eocd = bad.length - 22;
      bad[eocd + 16] = 0xFF;
      bad[eocd + 17] = 0xFF;
      bad[eocd + 18] = 0xFF;
      bad[eocd + 19] = 0x7F;
      await expectLater(read(bad), throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('central directory signature is wrong', () async {
      final bad = Uint8List.fromList(good.bytes);
      final eocd = bad.length - 22;
      final dirOffset = ByteData.sublistView(bad).getUint32(eocd + 16, Endian.little);
      bad[dirOffset] = 0x00;
      await expectLater(read(bad), throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('deflate data is damaged', () async {
      final bad = Uint8List.fromList(good.bytes);
      final r = good.ranges['a.txt']!;
      for (var i = r[0] + 40; i < r[1]; i++) {
        bad[i] ^= 0x5A;
      }
      final index = await read(bad);
      await expectLater(index.open(index.entries[0]),
          throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('checksum mismatch on otherwise valid data', () async {
      final bad = Uint8List.fromList(good.bytes);
      final eocd = bad.length - 22;
      final dirOffset = ByteData.sublistView(bad).getUint32(eocd + 16, Endian.little);
      bad[dirOffset + 16] ^= 0xFF; // crc32 of the first entry
      final index = await read(bad);
      await expectLater(index.open(index.entries[0]),
          throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('local header is wrong', () async {
      final bad = Uint8List.fromList(good.bytes);
      bad[good.ranges['b.bin']![0]] = 0x00;
      final index = await read(bad);
      await expectLater(index.open(index.entries[1]),
          throwsFlashback(FlashbackErrorCode.corruptZip));
    });

    test('encrypted entry', () async {
      final zip = buildZip([TestZipEntry('a.txt', hello, encryptedFlag: true)]);
      final index = await read(zip.bytes);
      expect(index.entries.single.isEncrypted, isTrue);
      await expectLater(index.open(index.entries.single),
          throwsFlashback(FlashbackErrorCode.encryptedZip));
    });

    test('AES entry (method 99)', () async {
      final zip = buildZip(
          [TestZipEntry('a.txt', hello, deflate: false, methodOverride: 99)]);
      final index = await read(zip.bytes);
      await expectLater(index.open(index.entries.single),
          throwsFlashback(FlashbackErrorCode.encryptedZip));
    });

    test('unsupported compression method', () async {
      final zip = buildZip(
          [TestZipEntry('a.txt', hello, deflate: false, methodOverride: 12)]);
      final index = await read(zip.bytes);
      await expectLater(index.open(index.entries.single),
          throwsFlashback(FlashbackErrorCode.unsupportedZip));
    });
  });
}
