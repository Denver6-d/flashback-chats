/// Pure-Dart core of Flashback Chats: parsers, normalized message model and
/// stats engine, shared by the Android app and the web worker.
///
/// Rules for this package (see docs/plan.md):
/// - no Flutter imports, no `dart:io`, no `dart:html` / `package:web`, no `dart:ui`;
/// - no network code of any kind.
library;

export 'src/instagram/ig_export.dart';
export 'src/instagram/ig_json.dart';
export 'src/instagram/ig_message.dart';
export 'src/instagram/ig_system_lines.dart';
export 'src/instagram/ig_text.dart';
export 'src/instagram/ig_thread.dart';
export 'src/io/byte_source.dart';
export 'src/io/chunked_utf8_lines.dart';
export 'src/model/chat_meta.dart';
export 'src/model/errors.dart';
export 'src/model/message_kind.dart';
export 'src/model/analysis_result.dart';
export 'src/model/message_table.dart';
export 'src/model/period.dart';
export 'src/session/analysis_session.dart';
export 'src/stats/card_variant.dart';
export 'src/stats/day_stats.dart';
export 'src/stats/fastest_replier.dart';
export 'src/stats/period_window.dart';
export 'src/stats/stats_engine.dart';
export 'src/stats/turn_classifier.dart';
export 'src/text/laugh_detector.dart';
export 'src/text/message_flags.dart';
export 'src/text/normalize.dart';
export 'src/text/question_detector.dart';
export 'src/text/word_counter.dart';
export 'src/whatsapp/wa_export.dart';
export 'src/whatsapp/wa_header.dart';
export 'src/whatsapp/wa_media_classifier.dart';
export 'src/whatsapp/wa_parser.dart';
export 'src/whatsapp/wa_sniffer.dart';
export 'src/zip/zip_index.dart';

/// Version of the core analysis logic.
const String flashbackCoreVersion = '0.1.0';
