import 'dart:typed_data';

import 'message_kind.dart';

/// Column-based message store. One row per message, no text retained.
///
/// Times are local wall-clock milliseconds held in a [Float64List]
/// (`Int64List` is not supported by dart2js).
class MessageTable {
  MessageTable([int capacity = 1024])
      : _tMs = Float64List(capacity),
        _sender = Uint8List(capacity),
        _kind = Uint8List(capacity),
        _flags = Uint8List(capacity),
        _wordHits = Uint16List(capacity);

  /// The message contains at least one laugh (text or caption).
  static const int flagLaugh = 1;

  /// A media message that carries user-typed text (a caption).
  static const int flagHasText = 2;

  /// The user-typed text (or caption) contains a question mark, "?" or "؟",
  /// outside links.
  static const int flagAsks = 4;

  static const int maxWordHits = 0xFFFF;

  Float64List _tMs;
  Uint8List _sender;
  Uint8List _kind;
  Uint8List _flags;
  Uint16List _wordHits;
  int _length = 0;

  int get length => _length;

  void add(double tMs, int sender, MessageKind kind, int flags) {
    if (_length == _tMs.length) _grow();
    _tMs[_length] = tMs;
    _sender[_length] = sender;
    _kind[_length] = kind.index;
    _flags[_length] = flags;
    _length++;
  }

  void _grow() {
    final n = _tMs.length * 2;
    _tMs = Float64List(n)..setRange(0, _length, _tMs);
    _sender = Uint8List(n)..setRange(0, _length, _sender);
    _kind = Uint8List(n)..setRange(0, _length, _kind);
    _flags = Uint8List(n)..setRange(0, _length, _flags);
    _wordHits = Uint16List(n)..setRange(0, _length, _wordHits);
  }

  double timeAt(int i) => _tMs[i];
  int senderAt(int i) => _sender[i];
  MessageKind kindAt(int i) => MessageKind.values[_kind[i]];
  int kindIndexAt(int i) => _kind[i];
  int flagsAt(int i) => _flags[i];
  bool hasLaugh(int i) => _flags[i] & flagLaugh != 0;
  bool hasText(int i) => _flags[i] & flagHasText != 0;
  bool asks(int i) => _flags[i] & flagAsks != 0;
  int wordHitsAt(int i) => _wordHits[i];

  void setTime(int i, double tMs) => _tMs[i] = tMs;

  void setWordHits(int i, int hits) {
    _wordHits[i] = hits > maxWordHits ? maxWordHits : hits;
  }

  void clearWordHits() => _wordHits.fillRange(0, _length, 0);
}
