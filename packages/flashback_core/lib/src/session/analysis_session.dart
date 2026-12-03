import 'dart:async';

import '../instagram/ig_export.dart';
import '../instagram/ig_thread.dart';
import '../io/byte_source.dart';
import '../model/analysis_result.dart';
import '../model/chat_meta.dart';
import '../model/message_kind.dart';
import '../model/message_table.dart';
import '../model/period.dart';
import '../stats/period_window.dart';
import '../stats/stats_engine.dart' as stats;
import '../text/word_counter.dart';
import '../whatsapp/wa_export.dart';
import '../whatsapp/wa_parser.dart';

/// Progress of the running step: [done] out of [total], in the step's own
/// unit (bytes while the file is parsed, messages while the word is counted).
typedef SessionProgress = void Function(int done, int total);

/// What the setup screen needs to know about a picked chat. Plain data: it
/// holds names, dates and counts, never message text.
class ChatInspection {
  const ChatInspection({
    required this.source,
    required this.participants,
    required this.firstDate,
    required this.lastDate,
    required this.days,
    required this.messages,
    required this.mediaTyping,
    required this.platform,
    required this.warnings,
  });

  factory ChatInspection.fromJson(Map<String, Object?> json) => ChatInspection(
        source: ChatSource.values.byName(json['source']! as String),
        participants: [
          for (final p in json['participants']! as List<Object?>) p! as String,
        ],
        firstDate: json['firstDate']! as String,
        lastDate: json['lastDate']! as String,
        days: (json['days']! as num).toInt(),
        messages: (json['messages']! as num).toInt(),
        mediaTyping: MediaTyping.values.byName(json['mediaTyping']! as String),
        platform: json['platform'] as String?,
        warnings: [
          for (final w in json['warnings']! as List<Object?>)
            ChatWarning.values.byName(w! as String),
        ],
      );

  final ChatSource source;

  /// Exactly two names, as written in the export.
  final List<String> participants;

  /// First and last message day, `YYYY-MM-DD`.
  final String firstDate;
  final String lastDate;

  /// Calendar days from the first to the last message, inclusive.
  final int days;

  /// Rows parsed (including calls and deleted messages).
  final int messages;
  final MediaTyping mediaTyping;

  /// "android" or "iphone" for WhatsApp.
  final String? platform;
  final List<ChatWarning> warnings;

  Map<String, Object?> toJson() => {
        'source': source.name,
        'participants': participants,
        'firstDate': firstDate,
        'lastDate': lastDate,
        'days': days,
        'messages': messages,
        'mediaTyping': mediaTyping.name,
        'platform': platform,
        'warnings': [for (final w in warnings) w.name],
      };
}

/// One analysis session over one picked chat (docs/plan.md, section 3.5).
///
/// WhatsApp: [inspect] opens the export, parses the chat and keeps the message
/// table. It rejects groups, one-sided chats and non-Gregorian exports.
///
/// Instagram: [openInstagram] lists the conversations of the export, then
/// [selectConversation] parses one. Another may be selected afterwards.
///
/// Both: [analyze] computes the stats of one period; it can be called again
/// with another period or word without parsing again.
///
/// The session runs in the Android isolate and in the web worker. The chat
/// text is held in memory only, until [dispose].
class AnalysisSession {
  WhatsAppChat? _chat;
  ByteSource? _text;
  IgExport? _export;
  IgChat? _igChat;

  bool get isInspected => _chat != null || _igChat != null;

  /// Opens [source] (a WhatsApp `.zip` or bare `.txt`) and parses the chat.
  ///
  /// The chat text is first copied into memory. [onTextInMemory] is called
  /// (and awaited) at that point: [source] is not touched afterwards, so the
  /// caller may close or delete the picked file there, before the parse.
  ///
  /// [onProgress] reports bytes of chat text parsed. Throws a
  /// `FlashbackException` for every file the app cannot use.
  Future<ChatInspection> inspect(
    ByteSource source, {
    DateTime? now,
    SessionProgress? onProgress,
    FutureOr<void> Function()? onTextInMemory,
  }) async {
    dispose();
    final opened = await openWhatsAppExport(source);
    final text = MemoryByteSource(
      await opened.read(0, opened.length),
      name: opened.name,
    );
    await onTextInMemory?.call();
    final chat = await parseWhatsAppChat(text, now: now, onProgress: onProgress);
    _text = text;
    _chat = chat;

    return _inspection(chat.table, chat.meta);
  }

  /// Opens an Instagram export, one zip or several [parts] of it, and lists
  /// its conversations, largest first. Only the zips' directories and the
  /// beginnings of message files are read. [onProgress] reports conversations.
  ///
  /// Throws a `FlashbackException` for files the app cannot use.
  Future<List<IgConversation>> openInstagram(
    List<ByteSource> parts, {
    SessionProgress? onProgress,
  }) async {
    dispose();
    final export = await IgExport.open(parts);
    final list = await export.conversations(onProgress: onProgress);
    _export = export;
    return list;
  }

  /// Parses conversation [id] of the open export. Its message files are read
  /// and nothing else. Afterwards [analyze] does not need the parts any more;
  /// selecting another conversation does.
  ///
  /// [onProgress] reports bytes of messages parsed. Throws `missingPart`,
  /// `groupChat`, `oneSidedChat` or `emptyChat`.
  Future<ChatInspection> selectConversation(
    int id, {
    LocalTime? localTime,
    SessionProgress? onProgress,
  }) async {
    final export = _export;
    if (export == null) {
      throw StateError('openInstagram() must complete first');
    }
    _igChat = null;
    final chat = await parseInstagramThread(
      export.thread(id),
      localTime: localTime,
      onProgress: onProgress,
    );
    _igChat = chat;
    return _inspection(chat.table, chat.meta);
  }

  static ChatInspection _inspection(MessageTable table, ChatMeta meta) {
    final firstDay = dayIndexOf(meta.firstMs);
    final lastDay = dayIndexOf(meta.lastMs);
    return ChatInspection(
      source: meta.source,
      participants: List.unmodifiable(meta.participants),
      firstDate: isoDate(firstDay),
      lastDate: isoDate(lastDay),
      days: lastDay - firstDay + 1,
      messages: table.length,
      mediaTyping: meta.mediaTyping,
      platform: meta.platform,
      warnings: List.unmodifiable(meta.warnings),
    );
  }

  /// Computes the stats of [period]. With a [customWord] the chat text is
  /// read once more to count it; [onProgress] then reports messages done out
  /// of all messages.
  ///
  /// A word the matcher cannot use (empty, no letters, too long) is ignored.
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    SessionProgress? onProgress,
  }) async {
    final chat = _chat;
    final text = _text;
    final igChat = _igChat;
    final table = chat?.table ?? igChat?.table;
    final meta = chat?.meta ?? igChat?.meta;
    if (table == null || meta == null) {
      throw StateError('a chat must be parsed before analyze()');
    }
    final total = table.length;
    final word = customWord?.trim();
    final matcher =
        word == null || word.isEmpty ? null : CustomWordMatcher.tryCreate(word);

    table.clearWordHits();
    if (matcher != null && igChat != null) {
      igChat.countWord(matcher, onProgress: onProgress);
    } else if (matcher != null && chat != null && text != null) {
      var row = 0;
      await parseWhatsAppText(
        text,
        chat.format,
        (t, sender, kind, body) {
          if (row < total && body.isNotEmpty) {
            table.setWordHits(row, matcher.count(body));
          }
          row++;
        },
        onProgress: onProgress == null
            ? null
            : (bytesRead, totalBytes) =>
                onProgress(row < total ? row : total, total),
      );
    }
    onProgress?.call(total, total);
    return stats.analyze(
      table,
      meta,
      period: period,
      customWord: matcher == null ? null : word,
    );
  }

  /// Forgets the chat.
  void dispose() {
    _chat = null;
    _text = null;
    _export = null;
    _igChat = null;
  }
}
