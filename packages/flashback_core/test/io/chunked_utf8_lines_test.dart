import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

Future<List<String>> _lines(List<int> bytes, int chunkSize) async {
  final out = <String>[];
  await forEachLine(
    MemoryByteSource(Uint8List.fromList(bytes)),
    out.add,
    chunkSize: chunkSize,
  );
  return out;
}

void main() {
  const text = 'هلا 😂😂😂\n\nsecond line \nثالث\u{200F}!\nlast without newline';
  final expected = text.split('\n');

  test('never splits a multi-byte character, whatever the chunk size',
      () async {
    final bytes = utf8.encode(text);
    for (final size in [1, 2, 3, 4, 5, 7, 16, 1024]) {
      expect(await _lines(bytes, size), expected, reason: 'chunk size $size');
    }
  });

  test('keeps trailing spaces and empty lines', () async {
    final lines = await _lines(utf8.encode('a \n\n b\n'), 2);
    expect(lines, ['a ', '', ' b']);
  });

  test('a final newline does not create an extra line', () async {
    expect(await _lines(utf8.encode('a\nb\n'), 3), ['a', 'b']);
    expect(await _lines(utf8.encode('a\nb\n\n'), 3), ['a', 'b', '']);
  });

  test('tolerates a BOM and CRLF line endings', () async {
    final bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode('one\r\ntwo\r\n\r\nthree')];
    for (final size in [1, 2, 5, 64]) {
      expect(await _lines(bytes, size), ['one', 'two', '', 'three'],
          reason: 'chunk size $size');
    }
  });

  test('reports progress up to the full length', () async {
    final bytes = Uint8List.fromList(utf8.encode('abc\ndef\nghi'));
    final seen = <int>[];
    await forEachLine(MemoryByteSource(bytes), (_) {},
        chunkSize: 4, onProgress: (done, total) {
      expect(total, bytes.length);
      seen.add(done);
    });
    expect(seen, [4, 8, 11]);
  });

  test('empty input yields no lines', () async {
    expect(await _lines(const [], 8), isEmpty);
  });

  test('SliceByteSource reads a window of its parent', () async {
    final parent = MemoryByteSource(Uint8List.fromList(utf8.encode('xxhello\nyy')));
    final slice = SliceByteSource(parent, 2, 6);
    final out = <String>[];
    await forEachLine(slice, out.add, chunkSize: 4);
    expect(out, ['hello']);
  });
}
