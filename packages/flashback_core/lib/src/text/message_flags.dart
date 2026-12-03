import '../model/message_kind.dart';
import '../model/message_table.dart';
import 'laugh_detector.dart';
import 'question_detector.dart';

/// The flags of one message row. [text] is what the user typed: the text of a
/// message or the caption of a media message; empty otherwise. The same for
/// every source.
int messageFlags(MessageKind kind, String text) {
  if (text.isEmpty) return 0;
  var flags = kind.isMedia ? MessageTable.flagHasText : 0;
  if (containsLaugh(text)) flags |= MessageTable.flagLaugh;
  if (asksQuestion(text)) flags |= MessageTable.flagAsks;
  return flags;
}
