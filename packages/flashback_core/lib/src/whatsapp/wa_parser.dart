import '../io/byte_source.dart';
import '../io/chunked_utf8_lines.dart';
import '../model/chat_meta.dart';
import '../model/errors.dart';
import '../model/message_kind.dart';
import '../model/message_table.dart';
import '../text/laugh_detector.dart';
import '../text/question_detector.dart';
import '../text/word_counter.dart';
import 'wa_header.dart';
import 'wa_media_classifier.dart';
import 'wa_sniffer.dart';

/// Called once per message, in file order. [sender] indexes
/// `WaFormat.participants`. [text] is the user-typed text: the body of a text
/// message or the caption of a media message; empty otherwise.
typedef WaMessageCallback = void Function(
    double tMs, int sender, MessageKind kind, String text);

/// Counters from a pass over the chat text.
class WaParseStats {
  int messages = 0;
  int systemLines = 0;
  int skippedLines = 0;
  bool groupSystemLine = false;
}

/// Builds messages out of header lines and continuation lines, classifies
/// them and reports them. Shared by the single-pass parse and by the second
/// pass, so both treat every line the same way.
class _Assembler {
  _Assembler(this._emit);

  /// [key] is whatever the caller gave to [start]: a timestamp in the second
  /// pass, a candidate index in the single pass.
  final void Function(double key, int sender, MessageKind kind, String text)
      _emit;
  final WaParseStats stats = WaParseStats();
  final WaClassifier _classifier = WaClassifier();

  bool _open = false;
  double _key = 0;
  int _sender = -1; // -1: a system line without a sender
  WaStyle _style = WaStyle.android;
  String _first = '';
  StringBuffer? _more;

  /// Starts a message whose body begins at [bodyStart] in [line].
  void start(double key, int sender, WaStyle style, String line, int bodyStart) {
    flush();
    _open = true;
    _key = key;
    _sender = sender;
    _style = style;
    _first = line.substring(bodyStart);
  }

  /// A line that is not a header: part of the current message, empty lines
  /// included.
  void continuation(String line) {
    if (!_open) {
      if (line.trim().isNotEmpty) stats.skippedLines++;
      return;
    }
    (_more ??= StringBuffer())
      ..write('\n')
      ..write(line);
  }

  void flush() {
    if (!_open) return;
    _open = false;
    final more = _more;
    final body = more == null ? _first : _first + more.toString();
    _more = null;
    if (_sender < 0) {
      stats.systemLines++;
      if (isGroupSystemLine(body)) stats.groupSystemLine = true;
      return;
    }
    _classifier.classify(_style, body);
    if (_classifier.kind == MessageKind.system) {
      stats.systemLines++;
      if (isGroupSystemLine(body)) stats.groupSystemLine = true;
      return;
    }
    stats.messages++;
    _emit(_key, _sender, _classifier.kind, _classifier.text);
  }
}

/// Reads the chat text with a fixed [format] and reports every message with
/// its text. System lines are dropped and counted.
///
/// This is the second pass: used for the custom word, and for the rare file
/// where some header-looking lines are message text.
Future<WaParseStats> parseWhatsAppText(
  ByteSource source,
  WaFormat format,
  WaMessageCallback onMessage, {
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  final asm = _Assembler(onMessage);
  final h = WaHeader();
  final names = format.participants;
  final accept = format.accept;
  final order = format.dateOrder;
  final style = format.style;
  var k = -1; // index of the current header-looking line

  await forEachLine(source, (line) {
    if (h.match(line)) {
      k++;
      if (k < accept.length && accept[k] != 0) {
        final t = h.timestamp(order);
        if (!t.isNaN) {
          final rest = h.restStart;
          for (var id = 0; id < names.length; id++) {
            final end = rest + names[id].length;
            if (line.startsWith(names[id], rest) && line.startsWith(': ', end)) {
              asm.start(t, id, style, line, end + 2);
              return;
            }
          }
          asm.start(t, -1, style, line, rest); // a system line
          return;
        }
      }
    }
    asm.continuation(line);
  }, onProgress: onProgress);
  asm.flush();
  return asm.stats;
}

/// A parsed WhatsApp chat: the message table plus chat-level facts.
class WhatsAppChat {
  WhatsAppChat(this.table, this.meta, this.format);

  final MessageTable table;
  final ChatMeta meta;
  final WaFormat format;
}

int _flagsFor(MessageKind kind, String text) {
  if (text.isEmpty) return 0;
  var flags = kind.isMedia ? MessageTable.flagHasText : 0;
  if (containsLaugh(text)) flags |= MessageTable.flagLaugh;
  if (asksQuestion(text)) flags |= MessageTable.flagAsks;
  return flags;
}

/// Parses a WhatsApp chat text (the `.txt` inside an export) into a
/// [MessageTable]. Laughs and question marks are detected here, in text
/// messages and captions, and stored as flags on the row; message text is not
/// kept.
///
/// The file is read once. Only when some header-looking lines turn out to be
/// message text (a pasted chat log) is it read a second time.
///
/// Pass [dateOrder] to override the detected order after asking the user.
///
/// Throws [FlashbackException]: `notWhatsApp`, `nonGregorianCalendar`,
/// `groupChat`, `oneSidedChat` or `emptyChat`.
Future<WhatsAppChat> parseWhatsAppChat(
  ByteSource source, {
  DateOrder? dateOrder,
  DateTime? now,
  void Function(int bytesRead, int totalBytes)? onProgress,
}) async {
  // Single pass: treat every header-looking line as a header, and remember
  // which candidate each row came from instead of its time.
  var table = MessageTable();
  final candidates = WaCandidates();
  final h = WaHeader();
  var tooManySenders = false;
  final asm = _Assembler((key, sender, kind, text) {
    if (!tooManySenders) table.add(key, sender, kind, _flagsFor(kind, text));
  });
  await forEachLine(source, (line) {
    if (h.match(line)) {
      final sender = candidates.add(h, line);
      if (sender >= 2) tooManySenders = true;
      asm.start((candidates.count - 1).toDouble(), sender, h.style, line,
          candidates.bodyStart);
      return;
    }
    asm.continuation(line);
  }, onProgress: onProgress);
  asm.flush();

  final decision = candidates.decide(dateOrder: dateOrder, now: now);
  final format = decision.format;
  if (format.manySenders) {
    throw const FlashbackException(FlashbackErrorCode.groupChat);
  }

  var stats = asm.stats;
  if (format.demotedHeaders == 0 && !tooManySenders) {
    // Every candidate is a real header: only the times are missing.
    final times = decision.times;
    for (var i = 0; i < table.length; i++) {
      table.setTime(i, times[table.timeAt(i).toInt()]);
    }
  } else {
    // Some candidates are message text: read again with the decided format.
    table = MessageTable();
    stats = await parseWhatsAppText(source, format, (t, sender, kind, text) {
      table.add(t, sender, kind, _flagsFor(kind, text));
    });
  }

  if (stats.groupSystemLine) {
    throw const FlashbackException(FlashbackErrorCode.groupChat);
  }
  final countable = [0, 0];
  var media = 0, untyped = 0;
  for (var i = 0; i < table.length; i++) {
    final kind = table.kindAt(i);
    if (kind.isCountable) countable[table.senderAt(i)]++;
    if (kind.isMedia) {
      media++;
      if (kind == MessageKind.mediaUnknown) untyped++;
    }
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
    if (format.demotedHeaders > format.pastedLines) ChatWarning.demotedHeaders,
    if (format.pastedLines > 0) ChatWarning.pastedLines,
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
    pastedLines: format.pastedLines,
    minutePrecision: !format.hasSeconds,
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
