import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:web/web.dart' as web;

/// Random access to a browser [web.Blob] (a picked `File`) with
/// `Blob.slice(start, end).arrayBuffer()`. Only the requested range is read:
/// the zip reader asks for the central directory and the chat entry, never
/// the whole file.
class BlobByteSource implements ByteSource {
  BlobByteSource(this.blob, {this.name = 'picked file'});

  final web.Blob blob;

  @override
  final String name;

  /// Bytes handed out so far, for tests and diagnostics.
  int bytesRead = 0;

  @override
  int get length => blob.size;

  @override
  Future<Uint8List> read(int start, int end) async {
    final buffer = await blob.slice(start, end).arrayBuffer().toDart;
    final bytes = buffer.toDart.asUint8List();
    bytesRead += bytes.length;
    return bytes;
  }
}
