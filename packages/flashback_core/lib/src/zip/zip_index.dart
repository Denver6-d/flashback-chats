import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart'
    show Inflate, InputMemoryStream, OutputMemoryStream, getCrc32;

import '../io/byte_source.dart';
import '../model/errors.dart';

/// One file listed in a zip's central directory.
class ZipEntry {
  ZipEntry({
    required this.name,
    required this.flags,
    required this.method,
    required this.crc32,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
  });

  final String name;
  final int flags;

  /// 0 = stored, 8 = deflate, 99 = AES.
  final int method;
  final int crc32;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;

  bool get isDirectory => name.endsWith('/');
  bool get isEncrypted => flags & 0x41 != 0 || method == 99;

  /// The part of [name] after the last `/`.
  String get baseName {
    final i = name.lastIndexOf('/');
    return i < 0 ? name : name.substring(i + 1);
  }
}

/// Reads a zip by random access: the end-of-central-directory record, the
/// zip64 records when present, and the central directory. File data is only
/// touched by [open], for the one entry asked for.
class ZipIndex {
  ZipIndex._(this._source, this.entries);

  final ByteSource _source;
  final List<ZipEntry> entries;

  static const int _sigEocd = 0x06054b50;
  static const int _sigZip64Locator = 0x07064b50;
  static const int _sigZip64Eocd = 0x06064b50;
  static const int _sigCentral = 0x02014b50;
  static const int _sigLocal = 0x04034b50;

  /// Largest central directory we are willing to load (about a million files).
  static const int maxDirectoryBytes = 128 * 1024 * 1024;

  /// Largest single entry we are willing to inflate into memory.
  static const int maxEntryBytes = 768 * 1024 * 1024;

  /// True when [source] starts with a zip signature.
  static Future<bool> looksLikeZip(ByteSource source) async {
    if (source.length < 4) return false;
    final b = await source.read(0, 4);
    return b[0] == 0x50 &&
        b[1] == 0x4B &&
        ((b[2] == 3 && b[3] == 4) ||
            (b[2] == 5 && b[3] == 6) ||
            (b[2] == 7 && b[3] == 8));
  }

  /// Reads the directory of [source]. Throws `corruptZip` when it cannot.
  static Future<ZipIndex> read(ByteSource source) async {
    final length = source.length;
    if (length < 22) throw _corrupt('too short');

    // End of central directory. First try the common case, a record with no
    // comment at the very end (plus room for a zip64 locator before it), so
    // that no file data is read. Only a zip with a comment needs the full
    // search window of 22 + 65535 bytes.
    var tailStart = length > 42 ? length - 42 : 0;
    var tail = await source.read(tailStart, length);
    var tv = ByteData.sublistView(tail);
    var eocd = tail.length - 22;
    if (tv.getUint32(eocd, Endian.little) != _sigEocd ||
        tv.getUint16(eocd + 20, Endian.little) != 0) {
      tailStart = length > 65557 ? length - 65557 : 0;
      tail = await source.read(tailStart, length);
      tv = ByteData.sublistView(tail);
      eocd = -1;
      for (var i = tail.length - 22; i >= 0; i--) {
        if (tv.getUint32(i, Endian.little) == _sigEocd &&
            i + 22 + tv.getUint16(i + 20, Endian.little) <= tail.length) {
          eocd = i;
          break;
        }
      }
      if (eocd < 0) throw _corrupt('no end-of-central-directory record');
    }

    var entryCount = tv.getUint16(eocd + 10, Endian.little);
    var dirSize = tv.getUint32(eocd + 12, Endian.little);
    var dirOffset = tv.getUint32(eocd + 16, Endian.little);

    // Zip64: a locator sits right before the end record.
    final needs64 = entryCount == 0xFFFF ||
        dirSize == 0xFFFFFFFF ||
        dirOffset == 0xFFFFFFFF;
    final locator = eocd - 20;
    if (locator >= 0 &&
        tv.getUint32(locator, Endian.little) == _sigZip64Locator) {
      final recordOffset = _u64(tv, locator + 8);
      if (recordOffset + 56 > length) throw _corrupt('zip64 record offset');
      final rec = ByteData.sublistView(
          await source.read(recordOffset, recordOffset + 56));
      if (rec.getUint32(0, Endian.little) != _sigZip64Eocd) {
        throw _corrupt('zip64 record signature');
      }
      entryCount = _u64(rec, 32);
      dirSize = _u64(rec, 40);
      dirOffset = _u64(rec, 48);
    } else if (needs64) {
      throw _corrupt('zip64 locator missing');
    }

    if (dirSize > maxDirectoryBytes || dirOffset + dirSize > length) {
      throw _corrupt('central directory out of range');
    }
    final dir = await source.read(dirOffset, dirOffset + dirSize);
    final dv = ByteData.sublistView(dir);
    final entries = <ZipEntry>[];
    var p = 0;
    for (var n = 0; n < entryCount; n++) {
      if (p + 46 > dir.length ||
          dv.getUint32(p, Endian.little) != _sigCentral) {
        throw _corrupt('central directory entry $n');
      }
      final flags = dv.getUint16(p + 8, Endian.little);
      final method = dv.getUint16(p + 10, Endian.little);
      final crc = dv.getUint32(p + 16, Endian.little);
      var compressed = dv.getUint32(p + 20, Endian.little);
      var uncompressed = dv.getUint32(p + 24, Endian.little);
      final nameLen = dv.getUint16(p + 28, Endian.little);
      final extraLen = dv.getUint16(p + 30, Endian.little);
      final commentLen = dv.getUint16(p + 32, Endian.little);
      var localOffset = dv.getUint32(p + 42, Endian.little);
      final nameStart = p + 46;
      final extraStart = nameStart + nameLen;
      final next = extraStart + extraLen + commentLen;
      if (next > dir.length) throw _corrupt('central directory entry $n');

      // Zip64 extended information (id 0x0001): only the fields whose
      // 32-bit value is the 0xFFFFFFFF placeholder, in this order.
      var e = extraStart;
      final extraEnd = extraStart + extraLen;
      while (e + 4 <= extraEnd) {
        final id = dv.getUint16(e, Endian.little);
        final size = dv.getUint16(e + 2, Endian.little);
        var q = e + 4;
        if (q + size > extraEnd) break;
        if (id == 0x0001) {
          if (uncompressed == 0xFFFFFFFF && q + 8 <= e + 4 + size) {
            uncompressed = _u64(dv, q);
            q += 8;
          }
          if (compressed == 0xFFFFFFFF && q + 8 <= e + 4 + size) {
            compressed = _u64(dv, q);
            q += 8;
          }
          if (localOffset == 0xFFFFFFFF && q + 8 <= e + 4 + size) {
            localOffset = _u64(dv, q);
          }
        }
        e += 4 + size;
      }

      final nameBytes = Uint8List.sublistView(dir, nameStart, extraStart);
      entries.add(ZipEntry(
        name: _decodeName(nameBytes, utf8Flag: flags & 0x800 != 0),
        flags: flags,
        method: method,
        crc32: crc,
        compressedSize: compressed,
        uncompressedSize: uncompressed,
        localHeaderOffset: localOffset,
      ));
      p = next;
    }
    return ZipIndex._(source, entries);
  }

  /// Checks that [entry] can be read and finds where its data starts.
  Future<int> _dataStart(ZipEntry entry) async {
    if (entry.isEncrypted) {
      throw const FlashbackException(FlashbackErrorCode.encryptedZip);
    }
    if (entry.method != 0 && entry.method != 8) {
      throw FlashbackException(
          FlashbackErrorCode.unsupportedZip, 'method ${entry.method}');
    }
    if (entry.uncompressedSize > maxEntryBytes) {
      throw const FlashbackException(
          FlashbackErrorCode.unsupportedZip, 'entry too large');
    }
    final length = _source.length;
    final lh = entry.localHeaderOffset;
    if (lh + 30 > length) throw _corrupt('local header offset');
    final head = ByteData.sublistView(await _source.read(lh, lh + 30));
    if (head.getUint32(0, Endian.little) != _sigLocal) {
      throw _corrupt('local header signature');
    }
    final dataStart = lh +
        30 +
        head.getUint16(26, Endian.little) +
        head.getUint16(28, Endian.little);
    if (dataStart + entry.compressedSize > length) {
      throw _corrupt('entry data out of range');
    }
    return dataStart;
  }

  /// The beginning of an entry: whatever its first [compressedBytes] bytes
  /// inflate to. Nothing else of the entry is read, and the checksum is not
  /// checked.
  Future<Uint8List> readHead(ZipEntry entry, int compressedBytes) async {
    final start = await _dataStart(entry);
    final size = entry.compressedSize < compressedBytes
        ? entry.compressedSize
        : compressedBytes;
    final data = await _source.read(start, start + size);
    if (entry.method == 0) return data;
    final out = OutputMemoryStream(size: size * 4 + 64);
    final inflate = Inflate.lazy(InputMemoryStream(data), output: out);
    try {
      while (inflate.inflateBlock()) {}
    } catch (_) {
      // The data was cut: what came out so far is the head.
    }
    return out.getBytes();
  }

  /// Opens one entry as a [ByteSource]. A stored entry is a window onto the
  /// zip (nothing is copied); a deflated entry is inflated into memory.
  ///
  /// Throws `encryptedZip`, `unsupportedZip` or `corruptZip`.
  Future<ByteSource> open(ZipEntry entry) async {
    final dataStart = await _dataStart(entry);
    final dataEnd = dataStart + entry.compressedSize;

    if (entry.method == 0) {
      if (entry.compressedSize != entry.uncompressedSize) {
        throw _corrupt('stored entry size mismatch');
      }
      return SliceByteSource(_source, dataStart, entry.compressedSize,
          name: entry.name);
    }

    final compressed = await _source.read(dataStart, dataEnd);
    Uint8List data;
    try {
      data = Inflate(compressed,
              uncompressedSize: entry.uncompressedSize, throwOnError: true)
          .getBytes();
    } catch (_) {
      throw _corrupt('inflate failed');
    }
    if (data.length != entry.uncompressedSize ||
        getCrc32(data) != entry.crc32) {
      throw _corrupt('entry checksum');
    }
    return MemoryByteSource(data, name: entry.name);
  }

  static FlashbackException _corrupt(String detail) =>
      FlashbackException(FlashbackErrorCode.corruptZip, detail);

  /// Little-endian unsigned 64-bit value as an int that is exact on the web
  /// (below 2^53). Larger values cannot be real offsets and are rejected.
  static int _u64(ByteData d, int offset) {
    final lo = d.getUint32(offset, Endian.little);
    final hi = d.getUint32(offset + 4, Endian.little);
    if (hi >= 0x200000) throw _corrupt('64-bit value out of range');
    return hi * 0x100000000 + lo;
  }

  static String _decodeName(Uint8List bytes, {required bool utf8Flag}) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      if (utf8Flag) return utf8.decode(bytes, allowMalformed: true);
      return latin1.decode(bytes);
    }
  }
}
