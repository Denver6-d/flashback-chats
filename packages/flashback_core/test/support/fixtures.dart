import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

/// Loads every file of `test/fixtures/<folder>` as raw bytes.
///
/// Uses a hybrid isolate so the same test code works on the VM and in Chrome,
/// where `dart:io` is not available.
Future<Map<String, Uint8List>> loadFixtures(String folder) async {
  final channel = spawnHybridCode(r'''
import 'dart:convert';
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

void hybridMain(StreamChannel<Object?> channel, Object? message) {
  final dir = Directory('test/fixtures/$message');
  final out = <String, String>{};
  for (final f in dir.listSync().whereType<File>()) {
    out[f.uri.pathSegments.last] = base64Encode(f.readAsBytesSync());
  }
  channel.sink.add(out);
  channel.sink.close();
}
''', message: folder);
  final raw = (await channel.stream.first) as Map<Object?, Object?>;
  return {
    for (final e in raw.entries)
      e.key! as String: base64Decode(e.value! as String),
  };
}

/// A fixed "today" so tests do not depend on the machine clock.
final DateTime testNow = DateTime(2026, 12, 2);

/// Local wall-clock milliseconds, as the parser reports them.
double at(int y, int mo, int d, int h, int mi, [int s = 0]) =>
    DateTime.utc(y, mo, d, h, mi, s).millisecondsSinceEpoch.toDouble();

class Row {
  Row(this.tMs, this.sender, this.kind, this.text);
  final double tMs;
  final int sender;
  final MessageKind kind;
  final String text;

  @override
  String toString() => '$sender ${kind.name} "$text"';
}

class Parsed {
  Parsed(this.chat, this.rows);
  final WhatsAppChat chat;
  final List<Row> rows;

  List<MessageKind> get kinds => [for (final r in rows) r.kind];
  List<int> get senders => [for (final r in rows) r.sender];
  List<double> get times => [for (final r in rows) r.tMs];
}

/// Parses a chat the way the app does (one pass, no text kept), then reads
/// it again with the decided format to collect the text of every message.
/// The two readings must agree row by row, which checks the single-pass parse
/// against the second pass on every chat the tests use.
Future<Parsed> parseBytes(Uint8List bytes, {DateOrder? dateOrder}) async {
  final source = MemoryByteSource(bytes);
  final chat =
      await parseWhatsAppChat(source, dateOrder: dateOrder, now: testNow);
  final rows = <Row>[];
  await parseWhatsAppText(source, chat.format,
      (t, s, k, text) => rows.add(Row(t, s, k, text)));
  final table = chat.table;
  expect(table.length, rows.length, reason: 'single pass vs second pass');
  for (var i = 0; i < rows.length; i++) {
    expect(table.timeAt(i), rows[i].tMs, reason: 'row $i time');
    expect(table.senderAt(i), rows[i].sender, reason: 'row $i sender');
    expect(table.kindAt(i), rows[i].kind, reason: 'row $i kind');
    expect(table.hasText(i), rows[i].kind.isMedia && rows[i].text.isNotEmpty,
        reason: 'row $i hasText');
    expect(table.hasLaugh(i),
        rows[i].text.isNotEmpty && containsLaugh(rows[i].text),
        reason: 'row $i laugh flag');
  }
  return Parsed(chat, rows);
}

Future<Parsed> parseText(String text, {DateOrder? dateOrder}) =>
    parseBytes(Uint8List.fromList(utf8.encode(text)), dateOrder: dateOrder);

/// Matches a [FlashbackException] with the given code.
Matcher throwsFlashback(FlashbackErrorCode code) => throwsA(
    isA<FlashbackException>().having((e) => e.code, 'code', code));

const String nnbsp = '\u{202F}';
const String rlmS = '\u{200F}';
const String lrmS = '\u{200E}';
