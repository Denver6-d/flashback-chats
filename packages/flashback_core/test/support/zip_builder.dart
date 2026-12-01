import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show Deflate, getCrc32;
import 'package:flashback_core/flashback_core.dart';

/// One file to put into a test zip.
class TestZipEntry {
  TestZipEntry(
    this.name,
    List<int> data, {
    this.deflate = true,
    this.encryptedFlag = false,
    this.methodOverride,
    this.utf8Flag = true,
    this.nameBytes,
  }) : data = Uint8List.fromList(data);

  TestZipEntry.text(String name, String text, {bool deflate = true})
      : this(name, utf8.encode(text), deflate: deflate);

  final String name;
  final Uint8List data;
  final bool deflate;

  /// Sets general-purpose bit 0 without actually encrypting.
  final bool encryptedFlag;

  /// Writes this compression method number instead of 0 / 8.
  final int? methodOverride;
  final bool utf8Flag;

  /// Raw name bytes, for names that are not UTF-8.
  final List<int>? nameBytes;
}

/// A zip plus where each entry's local header and data live, so tests can
/// prove which byte ranges were read.
class BuiltZip {
  BuiltZip(this.bytes, this.ranges, this.directoryOffset);
  final Uint8List bytes;

  /// Entry name → `[start, end)` of its local header and data.
  final Map<String, List<int>> ranges;

  /// Where the central directory starts; everything after it is index data.
  final int directoryOffset;
}

/// Builds a zip in memory. With [zip64], sizes and offsets go into zip64
/// records and the classic fields hold 0xFFFF… placeholders.
BuiltZip buildZip(
  List<TestZipEntry> entries, {
  bool zip64 = false,
  String comment = '',
}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  final ranges = <String, List<int>>{};

  void u16(BytesBuilder b, int v) => b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  void u64(BytesBuilder b, int v) {
    u32(b, v % 0x100000000);
    u32(b, v ~/ 0x100000000);
  }

  for (final e in entries) {
    final name = e.nameBytes ?? utf8.encode(e.name);
    final payload = e.deflate ? Deflate(e.data).getBytes() : e.data;
    final method = e.methodOverride ?? (e.deflate ? 8 : 0);
    final flags = (e.utf8Flag ? 0x800 : 0) | (e.encryptedFlag ? 1 : 0);
    final crc = getCrc32(e.data);
    final offset = out.length;

    u32(out, 0x04034b50);
    u16(out, zip64 ? 45 : 20);
    u16(out, flags);
    u16(out, method);
    u16(out, 0); // time
    u16(out, 0); // date
    u32(out, crc);
    u32(out, payload.length);
    u32(out, e.data.length);
    u16(out, name.length);
    u16(out, 0);
    out.add(name);
    out.add(payload);
    ranges[e.name] = [offset, out.length];

    u32(central, 0x02014b50);
    u16(central, zip64 ? 45 : 20);
    u16(central, zip64 ? 45 : 20);
    u16(central, flags);
    u16(central, method);
    u16(central, 0);
    u16(central, 0);
    u32(central, crc);
    u32(central, zip64 ? 0xFFFFFFFF : payload.length);
    u32(central, zip64 ? 0xFFFFFFFF : e.data.length);
    u16(central, name.length);
    u16(central, zip64 ? 28 : 0);
    u16(central, 0); // comment
    u16(central, 0); // disk
    u16(central, 0); // internal attributes
    u32(central, 0); // external attributes
    u32(central, zip64 ? 0xFFFFFFFF : offset);
    central.add(name);
    if (zip64) {
      u16(central, 0x0001);
      u16(central, 24);
      u64(central, e.data.length);
      u64(central, payload.length);
      u64(central, offset);
    }
  }

  final dirOffset = out.length;
  final dir = central.toBytes();
  out.add(dir);

  if (zip64) {
    final recordOffset = out.length;
    u32(out, 0x06064b50);
    u64(out, 44);
    u16(out, 45);
    u16(out, 45);
    u32(out, 0);
    u32(out, 0);
    u64(out, entries.length);
    u64(out, entries.length);
    u64(out, dir.length);
    u64(out, dirOffset);
    u32(out, 0x07064b50);
    u32(out, 0);
    u64(out, recordOffset);
    u32(out, 1);
  }

  final commentBytes = utf8.encode(comment);
  u32(out, 0x06054b50);
  u16(out, 0);
  u16(out, 0);
  u16(out, zip64 ? 0xFFFF : entries.length);
  u16(out, zip64 ? 0xFFFF : entries.length);
  u32(out, zip64 ? 0xFFFFFFFF : dir.length);
  u32(out, zip64 ? 0xFFFFFFFF : dirOffset);
  u16(out, commentBytes.length);
  out.add(commentBytes);

  return BuiltZip(out.toBytes(), ranges, dirOffset);
}

/// Wraps a source and records every byte range that is read.
class RecordingByteSource implements ByteSource {
  RecordingByteSource(this.inner);

  final ByteSource inner;
  final List<List<int>> reads = [];

  @override
  String get name => inner.name;

  @override
  int get length => inner.length;

  @override
  Future<Uint8List> read(int start, int end) {
    reads.add([start, end]);
    return inner.read(start, end);
  }

  /// True when any recorded read overlaps `[start, end)`.
  bool touched(int start, int end) =>
      reads.any((r) => r[0] < end && start < r[1]);
}

/// Deterministic filler bytes that do not compress to nothing.
Uint8List fakeMedia(int length, [int seed = 7]) {
  final b = Uint8List(length);
  var x = seed;
  for (var i = 0; i < length; i++) {
    x = (x * 1103515245 + 12345) & 0x7FFFFFFF;
    b[i] = (x >> 16) & 0xFF;
  }
  return b;
}
