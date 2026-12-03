import 'message_kind.dart';

/// Order of the date components in a WhatsApp header.
enum DateOrder { dayMonthYear, monthDayYear, yearMonthDay }

/// Non-fatal observations about a parsed chat.
enum ChatWarning {
  /// Day and month could not be told apart from the file; a default was used
  /// and the UI should ask the user.
  dateOrderAmbiguous,

  /// Lines that looked like headers were treated as message text
  /// (for example a pasted chat log).
  demotedHeaders,

  /// Text appeared before the first message header.
  leadingLinesSkipped,

  /// Lines from a third person who is not established were kept as text of
  /// the previous message (a pasted block from another chat).
  pastedLines,
}

/// Chat-level facts produced by a parser.
class ChatMeta {
  ChatMeta({
    required this.source,
    required this.participants,
    required this.firstMs,
    required this.lastMs,
    required this.mediaTyping,
    this.platform,
    this.dateOrder,
    this.systemLines = 0,
    this.skippedLines = 0,
    this.demotedHeaders = 0,
    this.pastedLines = 0,
    this.minutePrecision = false,
    this.warnings = const [],
  });

  final ChatSource source;

  /// Exactly two names, byte-exact as written in the export, in order of first
  /// appearance. A message's sender column is an index into this list.
  final List<String> participants;

  /// Local wall-clock time of the first and last row, in milliseconds.
  final double firstMs;
  final double lastMs;

  final MediaTyping mediaTyping;

  /// "android" or "iphone" for WhatsApp exports.
  final String? platform;
  final DateOrder? dateOrder;

  /// System lines dropped (encryption notice and similar).
  final int systemLines;

  /// Non-empty lines before the first header, which belong to no message.
  final int skippedLines;

  /// Header-looking lines kept as message text.
  final int demotedHeaders;

  /// Third-person lines kept as message text; included in [demotedHeaders].
  final int pastedLines;

  /// Timestamps have no seconds (WhatsApp on Android): a reply in the same
  /// minute measures 0, the next minute 60 seconds. A fact about the file; no
  /// stat depends on it.
  final bool minutePrecision;

  final List<ChatWarning> warnings;

  Map<String, Object?> toJson() => {
        'source': source.name,
        'participants': participants,
        'firstMs': firstMs,
        'lastMs': lastMs,
        'mediaTyping': mediaTyping.name,
        'platform': platform,
        'dateOrder': dateOrder?.name,
        'systemLines': systemLines,
        'skippedLines': skippedLines,
        'demotedHeaders': demotedHeaders,
        'pastedLines': pastedLines,
        'minutePrecision': minutePrecision,
        'warnings': [for (final w in warnings) w.name],
      };
}
