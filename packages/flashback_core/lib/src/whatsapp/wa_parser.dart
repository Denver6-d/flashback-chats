import '../io/byte_source.dart';
import '../io/chunked_utf8_lines.dart';
import '../model/chat_meta.dart';
import '../model/errors.dart';
import '../model/message_kind.dart';
import '../model/message_table.dart';
import '../text/laugh_detector.dart';
import '../text/word_counter.dart';
import 'wa_header.dart';
import 'wa_media_classifier.dart';
import 'wa_sniffer.dart';

/// Called once per message, in file order. [sender] indexes
/// `WaFormat.participants`. [text] is the user-typed text: the body of a text
/// message or the caption of a media message; empty otherwise.
typedef WaMessageCallback = void Function(
    double tMs, int sender, MessageKind kind, String text);

/// Counters from the second pass.
class WaParseStats {
  int messages = 0;
  int systemLines = 0;
  int skippedLines = 0;
  bool groupSystemLine = false;
}

/// Second pass: reads the chat text with a fixed [format] and reports every
/// message. System lines are dropped and counted.
Future<WaParseStats> parseWhatsAppText(
  ByteSource source,
  WaFormat format,
  WaMessageCallback onMessage, {
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  final stats = WaParseStats();
  final h = WaHeader();
  final classifier = WaClassifier();
  final senderIndex = <String, int>{
    for (var i = 0; i < format.participants.length; i++)
      format.participants[i]: i
  };
  final accept = format.accept;
  final order = format.dateOrder;
  final style = format.style;

  var k = -1; // index of the current header-looking line
  var open = false;
  var curT = 0.0;
  var curSender = -1; // -1: a system line without a sender
  var curFirst = '';
  StringBuffer? curMore;

  void flush() {
    if (!open) return;
    open = false;
    final more = curMore;
    final body = more == null ? curFirst : curFirst + more.toString();
    curMore = null;
    if (curSender < 0) {
      stats.systemLines++;
      if (isGroupSystemLine(body)) stats.groupSystemLine = true;
      return;
    }
    classifier.classify(style, body);
    if (classifier.kind == MessageKind.system) {
      stats.systemLines++;
      if (isGroupSystemLine(body)) stats.groupSystemLine = true;
      return;
    }
    stats.messages++;
    onMessage(curT, curSender, classifier.kind, classifier.text);
  }

  await forEachLine(source, (line) {
    if (h.match(line)) {
      k++;
      if (k < accept.length && accept[k] != 0) {
        final t = h.timestamp(order);
        if (!t.isNaN) {
          flush();
          open = true;
          curT = t;
          final rest = h.restStart;
          final i = line.indexOf(': ', rest);
          final id = i > rest ? senderIndex[line.substring(rest, i)] : null;
          if (id == null) {
            curSender = -1;
            curFirst = line.substring(rest);
          } else {
            curSender = id;
            curFirst = line.substring(i + 2);
          }
          return;
        }
      }
    }
    // A continuation line: part of the current message, empty lines included.
    if (!open) {
      if (line.trim().isNotEmpty) stats.skippedLines++;
      return;
    }
    (curMore ??= StringBuffer())
      ..write('\n')
      ..write(line);
  }, onProgress: onProgress);
  flush();
  return stats;
}

/// A parsed WhatsApp chat: the message table plus chat-level facts.
class WhatsAppChat {
  WhatsAppChat(this.table, this.meta, this.format);

  final MessageTable table;
  final ChatMeta meta;
  final WaFormat format;
}

/// Parses a WhatsApp chat text (the `.txt` inside an export) into a
/// [MessageTable].
///
/// Pass [dateOrder] to override the detected order after asking the user.
/// [onMessage] also receives every message with its text, which the table
/// does not keep. Laughs are detected here, in text messages and captions,
/// and stored as a flag on the row.
///
/// Throws [FlashbackException]: `notWhatsApp`, `nonGregorianCalendar`,
/// `groupChat`, `oneSidedChat` or `emptyChat`.
Future<WhatsAppChat> parseWhatsAppChat(
  ByteSource source, {
  DateOrder? dateOrder,
  DateTime? now,
  WaMessageCallback? onMessage,
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  final format = await sniffWhatsApp(source, dateOrder: dateOrder, now: now);
  if (format.manySenders) {
    throw const FlashbackException(FlashbackErrorCode.groupChat);
  }

  final table = MessageTable();
  final countable = [0, 0];
  var media = 0, untyped = 0;
  final stats = await parseWhatsAppText(source, format, (t, sender, kind, text) {
    var flags = 0;
    if (kind.isMedia) {
      media++;
      if (kind == MessageKind.mediaUnknown) untyped++;
      if (text.isNotEmpty) flags |= MessageTable.flagHasText;
    }
    if (text.isNotEmpty && containsLaugh(text)) flags |= MessageTable.flagLaugh;
    if (kind.isCountable) countable[sender]++;
    table.add(t, sender, kind, flags);
    onMessage?.call(t, sender, kind, text);
  }, onProgress: onProgress);

  if (stats.groupSystemLine) {
    throw const FlashbackException(FlashbackErrorCode.groupChat);
  }
  if (countable[0] + countable[1] == 0) {
    throw const FlashbackException(FlashbackErrorCode.emptyChat);
  }
  if (format.participants.length < 2 || countable[0] == 0 || countable[1] == 0) {
    throw const FlashbackException(FlashbackErrorCode.oneSidedChat);
  }

  final typing = untyped == 0
      ? MediaTyping.full
      : (untyped == media ? MediaTyping.none : MediaTyping.partial);
  final warnings = <ChatWarning>[
    if (format.dateOrderAmbiguous) ChatWarning.dateOrderAmbiguous,
    if (format.demotedHeaders > 0) ChatWarning.demotedHeaders,
    if (stats.skippedLines > 0) ChatWarning.leadingLinesSkipped,
  ];
  final meta = ChatMeta(
    source: ChatSource.whatsapp,
    participants: List.unmodifiable(format.participants),
    firstMs: table.timeAt(0),
    lastMs: table.timeAt(table.length - 1),
    mediaTyping: typing,
    platform: format.style == WaStyle.iphone ? 'iphone' : 'android',
    dateOrder: format.dateOrder,
    systemLines: stats.systemLines,
    skippedLines: stats.skippedLines,
    demotedHeaders: format.demotedHeaders,
    warnings: warnings,
  );
  return WhatsAppChat(table, meta, format);
}

/// Second, cheap pass for the custom word: re-reads the chat text and stores
/// how often [matcher] occurs in each message (text messages and captions;
/// never placeholders, file names or system lines).
///
/// [text] must be the same chat text [chat] was parsed from.
Future<void> countWhatsAppWord(
  WhatsAppChat chat,
  ByteSource text,
  CustomWordMatcher matcher, {
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  final table = chat.table..clearWordHits();
  var row = 0;
  await parseWhatsAppText(text, chat.format, (t, sender, kind, body) {
    if (row < table.length && body.isNotEmpty) {
      table.setWordHits(row, matcher.count(body));
    }
    row++;
  }, onProgress: onProgress);
}
