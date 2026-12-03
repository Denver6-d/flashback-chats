import 'dart:convert';
import 'dart:typed_data';

import 'ig_text.dart';

/// The top-level facts of a thread file.
class IgThreadHead {
  const IgThreadHead({this.participants, this.title});

  /// Repaired names of the people; null when the key was not reached.
  final List<String>? participants;

  /// Repaired title; null when the key was not reached. It stands after the
  /// messages, so it is only reached in a whole file.
  final String? title;
}

/// Reads `participants` and `title` from the bytes of a thread file, or from
/// its first bytes only. Walks over the top-level keys and steps over their
/// values without decoding them: no message is parsed.
IgThreadHead scanThreadHead(Uint8List bytes) {
  final s = _Scanner(bytes);
  List<String>? participants;
  String? title;
  if (!s.enter()) return const IgThreadHead();
  while (true) {
    final key = s.key();
    if (key == null) break;
    final start = s.at;
    if (!s.skipValue()) break;
    if (key == 'participants') {
      participants = _names(s.decode(start));
    } else if (key == 'title') {
      final value = s.decode(start);
      if (value is String) title = fixMojibake(value);
    }
    if (participants != null && title != null) break;
  }
  return IgThreadHead(participants: participants, title: title);
}

/// How Instagram names its assistant. Either person can call it inside a chat,
/// and it then writes like a sender. It is never a person.
const String metaAiName = 'Meta AI';

/// The repaired names of a `participants` array, without [metaAiName].
List<String>? _names(Object? value) => value is List
    ? [
        for (final p in value)
          if (p is Map && p['name'] is String)
            if (fixMojibake(p['name'] as String) case final name
                when name != metaAiName)
              name,
      ]
    : null;

/// The people in the `participants` key of a decoded thread file.
List<String> participantNames(Object? participants) =>
    _names(participants) ?? const [];

class _Scanner {
  _Scanner(this.bytes);

  final Uint8List bytes;
  int at = 0;

  void _space() {
    while (at < bytes.length && bytes[at] <= 0x20) {
      at++;
    }
  }

  /// Steps into the top-level object, past a byte-order mark.
  bool enter() {
    if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB) at = 3;
    _space();
    if (at >= bytes.length || bytes[at] != 0x7B) return false;
    at++;
    return true;
  }

  /// The next key, leaving [at] at its value; null at the end.
  String? key() {
    _space();
    if (at < bytes.length && bytes[at] == 0x2C) {
      at++;
      _space();
    }
    if (at >= bytes.length || bytes[at] != 0x22) return null;
    final start = at;
    if (!_skipString()) return null;
    final key = decode(start);
    _space();
    if (at >= bytes.length || bytes[at] != 0x3A) return null;
    at++;
    _space();
    return key is String ? key : null;
  }

  /// Steps over a string that begins at [at]; false when it does not end.
  bool _skipString() {
    at++;
    while (at < bytes.length) {
      final c = bytes[at];
      if (c == 0x5C) {
        at += 2;
        continue;
      }
      at++;
      if (c == 0x22) return true;
    }
    return false;
  }

  /// Steps over one value; false when the bytes end inside it.
  bool skipValue() {
    if (at >= bytes.length) return false;
    if (bytes[at] == 0x22) return _skipString();
    var depth = 0;
    while (at < bytes.length) {
      final c = bytes[at];
      if (c == 0x22) {
        if (!_skipString()) return false;
        continue;
      }
      if (c == 0x7B || c == 0x5B) {
        depth++;
      } else if (c == 0x7D || c == 0x5D) {
        if (depth == 0) return true; // the end of the top-level object
        depth--;
        if (depth == 0) {
          at++;
          return true;
        }
      } else if (c == 0x2C && depth == 0) {
        return true;
      }
      at++;
    }
    return false;
  }

  /// The JSON value between [start] and [at].
  Object? decode(int start) {
    try {
      return jsonDecode(
        utf8.decode(Uint8List.sublistView(bytes, start, at),
            allowMalformed: true),
      );
    } on FormatException {
      return null;
    }
  }
}
