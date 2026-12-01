import 'dart:typed_data';

/// Random-access bytes: a file on Android, a browser `File` in the web worker,
/// or memory in tests. Lets us read only the parts of a zip we need.
abstract class ByteSource {
  String get name;
  int get length;

  /// Bytes in `[start, end)`. Callers keep the range inside `[0, length]`.
  Future<Uint8List> read(int start, int end);
}

/// A [ByteSource] over bytes already in memory.
class MemoryByteSource implements ByteSource {
  MemoryByteSource(this.bytes, {this.name = 'memory'});

  final Uint8List bytes;

  @override
  final String name;

  @override
  int get length => bytes.length;

  @override
  Future<Uint8List> read(int start, int end) async =>
      Uint8List.sublistView(bytes, start, end);
}

/// A window `[offset, offset + length)` onto another source, without copying.
class SliceByteSource implements ByteSource {
  SliceByteSource(this.parent, this.offset, this.length, {String? name})
      : name = name ?? parent.name;

  final ByteSource parent;
  final int offset;

  @override
  final int length;

  @override
  final String name;

  @override
  Future<Uint8List> read(int start, int end) =>
      parent.read(offset + start, offset + end);
}
