import 'dart:convert';
import 'dart:typed_data';

import '../model/chat_meta.dart';
import '../model/errors.dart';
import '../model/message_kind.dart';
import '../model/message_table.dart';
import '../text/message_flags.dart';
import '../text/word_counter.dart';
import 'ig_export.dart';
import 'ig_json.dart';
import 'ig_message.dart';

/// Turns an instant (UTC milliseconds) into the local wall-clock time, in
/// milliseconds, that the stats work with.
typedef LocalTime = double Function(double utcMs);

/// The device's own time zone.
double deviceLocalTime(double utcMs) =>
    utcMs +
    DateTime.fromMillisecondsSinceEpoch(utcMs.toInt())
        .timeZoneOffset
        .inMilliseconds;

/// [deviceLocalTime], remembered per day: asking the system for every message
/// takes longer than everything else together.
class DeviceClock {
  final Map<int, double> _offsetOfDay = {};
  static const double _dayMs = 86400000;

  static double _offset(double utcMs) => deviceLocalTime(utcMs) - utcMs;

  double call(double utcMs) {
    final day = (utcMs / _dayMs).floor();
    final offset = _offsetOfDay[day] ??= () {
      final start = _offset(day * _dayMs);
      // Not a number on a day when the clocks change.
      return start == _offset((day + 1) * _dayMs - 1) ? start : double.nan;
    }();
    return offset.isNaN ? deviceLocalTime(utcMs) : utcMs + offset;
  }
}

/// A parsed Instagram conversation: the message table plus what the sender
/// typed in each row, kept in memory for the custom word only.
class IgChat {
  IgChat._(this.table, this.meta, this._texts, this._ends);

  final MessageTable table;
  final ChatMeta meta;

  /// The texts of all rows in UTF-8, one after another, and where each ends.
  final Uint8List _texts;
  final Uint32List _ends;

  /// What the sender typed in [row].
  String textAt(int row) {
    final start = row == 0 ? 0 : _ends[row - 1];
    return start == _ends[row]
        ? ''
        : utf8.decode(Uint8List.sublistView(_texts, start, _ends[row]));
  }

  /// Stores how often [matcher] occurs in each message.
  void countWord(
    CustomWordMatcher matcher, {
    void Function(int done, int total)? onProgress,
  }) {
    table.clearWordHits();
    final n = table.length;
    for (var row = 0; row < n; row++) {
      final text = textAt(row);
      if (text.isNotEmpty) table.setWordHits(row, matcher.count(text));
      if (row % 5000 == 4999) onProgress?.call(row + 1, n);
    }
  }
}

/// Rows in the order they are read, newest first.
class _Rows {
  final List<double> utcMs = [];
  final List<int> sender = [];
  final List<MessageKind> kind = [];
  final List<String> text = [];
}

/// Parses a conversation: merges its message files, which are newest first,
/// and sorts by time. Reactions are dropped and counted as system lines.
///
/// The newest file's list of participants, without Meta AI, says who the two
/// people are; how many different names write does not matter. Whatever
/// anybody else writes is dropped as if it were not in the file, so no stat
/// can see it.
///
/// Throws `groupChat`, `oneSidedChat`, `emptyChat` or `notInstagram` (a file
/// that is not a thread file).
Future<IgChat> parseInstagramThread(
  IgThreadFiles files, {
  LocalTime? localTime,
  void Function(int bytesDone, int bytesTotal)? onProgress,
}) async {
  var totalBytes = 0;
  for (var i = 0; i < files.count; i++) {
    totalBytes += files.bytesOf(i);
  }

  List<String>? participants;
  var namesBoth = false;
  final names = <String>[];
  final idOf = <String, int>{};
  int id(String name) => idOf.putIfAbsent(name, () {
        names.add(name);
        return names.length - 1;
      });

  final rows = _Rows();
  var systemLines = 0, doneBytes = 0;
  for (var f = 0; f < files.count; f++) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(await files.read(f)));
    } on FormatException {
      throw const FlashbackException(FlashbackErrorCode.notInstagram, 'json');
    }
    final messages = json is Map ? json['messages'] : null;
    if (json is! Map || messages is! List) {
      throw const FlashbackException(
          FlashbackErrorCode.notInstagram, 'no messages');
    }
    if (participants == null) {
      participants = participantNames(json['participants']);
      if (participants.length > 2) {
        throw const FlashbackException(FlashbackErrorCode.groupChat);
      }
      participants.forEach(id);
      namesBoth = names.length == 2;
    }
    final size = files.bytesOf(f);
    for (var i = 0; i < messages.length; i++) {
      final m = IgMessage.from(messages[i]);
      if (m == null || m.sender == metaAiName) continue;
      // A deleted account may stand for one of the two: _people decides.
      if (namesBoth &&
          m.sender != deletedAccountName &&
          !idOf.containsKey(m.sender)) {
        continue;
      }
      if (m.kind == MessageKind.system) {
        systemLines++;
        continue;
      }
      rows.utcMs.add(m.utcMs);
      rows.sender.add(id(m.sender));
      rows.kind.add(m.kind);
      rows.text.add(m.text);
      if (i % 1000 == 999) {
        onProgress?.call(
            doneBytes + size * (i + 1) ~/ messages.length, totalBytes);
      }
    }
    doneBytes += size;
    onProgress?.call(doneBytes, totalBytes);
  }

  final people = _people(rows, names, namesBoth: namesBoth);
  return _build(
      rows, people, files, localTime ?? DeviceClock().call, systemLines);
}

/// Who wrote what: the two names, and for each sender id which of them it is,
/// or -1 for neither.
({List<String> names, List<int> side}) _people(
  _Rows rows,
  List<String> names, {
  required bool namesBoth,
}) {
  final countable = List<int>.filled(names.length, 0);
  for (var i = 0; i < rows.sender.length; i++) {
    if (rows.kind[i].isCountable) countable[rows.sender[i]]++;
  }
  if (countable.every((c) => c == 0)) {
    throw const FlashbackException(FlashbackErrorCode.emptyChat);
  }
  final writers = [
    for (var i = 0; i < names.length; i++)
      if (countable[i] > 0) i,
  ];
  final side = List<int>.filled(names.length, namesBoth ? -1 : 1);
  if (!namesBoth) {
    // The list does not name both people: take them from the messages.
    if (writers.length > 2) {
      throw const FlashbackException(FlashbackErrorCode.groupChat);
    }
    if (writers.length < 2) {
      throw const FlashbackException(FlashbackErrorCode.oneSidedChat);
    }
    side[writers[0]] = 0;
    return (names: [names[writers[0]], names[writers[1]]], side: side);
  }
  side[0] = 0;
  side[1] = 1;
  // A third name can only be a deleted account that is not in the list. It is
  // the person in the list who never writes, if there is one.
  if (names.length > 2) {
    if (countable[0] == 0 && countable[1] > 0) side[2] = 0;
    if (countable[1] == 0 && countable[0] > 0) side[2] = 1;
  }
  final wrote = {
    for (final w in writers)
      if (side[w] >= 0) side[w],
  };
  if (wrote.length < 2) {
    throw const FlashbackException(FlashbackErrorCode.oneSidedChat);
  }
  return (names: [names[0], names[1]], side: side);
}

IgChat _build(
  _Rows rows,
  ({List<String> names, List<int> side}) people,
  IgThreadFiles files,
  LocalTime localTime,
  int systemLines,
) {
  // Files and the messages inside them run from new to old. Reversed, they
  // are already in order; messages of the same millisecond stay that way
  // because equal times compare by position.
  final n = rows.utcMs.length;
  final order = List<int>.generate(n, (i) => n - 1 - i);
  var sorted = true;
  for (var i = 1; i < n && sorted; i++) {
    sorted = rows.utcMs[order[i - 1]] <= rows.utcMs[order[i]];
  }
  if (!sorted) {
    order.sort((a, b) {
      final byTime = rows.utcMs[a].compareTo(rows.utcMs[b]);
      return byTime != 0 ? byTime : b - a;
    });
  }

  final table = MessageTable(n == 0 ? 1 : n);
  final texts = BytesBuilder(copy: false);
  final ends = Uint32List(n);
  final seen = <String>{};
  var seenMs = double.nan;
  var row = 0;
  for (final i in order) {
    final side = people.side[rows.sender[i]];
    if (side < 0) continue; // neither of the two
    if (files.mixed) {
      // Two exports hold the same message: keep one.
      if (rows.utcMs[i] != seenMs) {
        seenMs = rows.utcMs[i];
        seen.clear();
      }
      if (!seen.add('${rows.sender[i]} ${rows.kind[i].index} '
          '${rows.text[i]}')) {
        continue;
      }
    }
    final text = rows.text[i];
    table.add(
      localTime(rows.utcMs[i]),
      side,
      rows.kind[i],
      messageFlags(rows.kind[i], text),
    );
    if (text.isNotEmpty) texts.add(utf8.encode(text));
    ends[row++] = texts.length;
  }

  return IgChat._(
    table,
    ChatMeta(
      source: ChatSource.instagram,
      participants: List.unmodifiable(people.names),
      firstMs: table.timeAt(0),
      lastMs: table.timeAt(table.length - 1),
      mediaTyping: MediaTyping.full,
      systemLines: systemLines,
    ),
    texts.takeBytes(),
    ends,
  );
}
