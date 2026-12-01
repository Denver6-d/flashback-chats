import '../io/byte_source.dart';
import '../model/chat_meta.dart';
import '../model/errors.dart';
import '../model/message_kind.dart';
import '../zip/zip_index.dart';
import 'wa_parser.dart';

const String _arabicChatName = 'دردشة في واتساب مع';
final RegExp _englishChatName = RegExp(r'^WhatsApp Chat with .*\.txt$');
final RegExp _leadingMarks =
    RegExp('^[\u{200E}\u{200F}\u{202A}-\u{202E}\u{2066}-\u{2069}\u{FEFF}]+');

/// Picks the chat text entry of a WhatsApp export zip
/// (docs/whatsapp-formats.md, section 1):
///
/// 1. `_chat.txt` (iPhone);
/// 2. `WhatsApp Chat with <name>.txt` (Android, English) or a name containing
///    «دردشة في واتساب مع» (Android, Arabic);
/// 3. otherwise the only `.txt` in the zip.
///
/// Throws `noChatInZip` or `ambiguousChatInZip`.
ZipEntry findWhatsAppChatEntry(List<ZipEntry> entries) {
  final files = [
    for (final e in entries)
      if (!e.isDirectory &&
          !e.name.startsWith('__MACOSX/') &&
          !e.baseName.startsWith('._') &&
          e.baseName.toLowerCase().endsWith('.txt'))
        e
  ];

  ZipEntry? single(List<ZipEntry> list) {
    if (list.length == 1) return list.first;
    // Prefer an entry at the root of the zip over nested ones.
    final root = [
      for (final e in list)
        if (!e.name.contains('/')) e
    ];
    return root.length == 1 ? root.first : null;
  }

  final tiers = <List<ZipEntry>>[
    [
      for (final e in files)
        if (e.baseName == '_chat.txt') e
    ],
    [
      for (final e in files)
        if (_isAndroidChatName(e.baseName)) e
    ],
    files,
  ];
  for (final tier in tiers) {
    if (tier.isEmpty) continue;
    final pick = single(tier);
    if (pick != null) return pick;
    throw const FlashbackException(FlashbackErrorCode.ambiguousChatInZip);
  }
  throw const FlashbackException(FlashbackErrorCode.noChatInZip);
}

bool _isAndroidChatName(String baseName) {
  final name = baseName.replaceFirst(_leadingMarks, '');
  return _englishChatName.hasMatch(name) || name.contains(_arabicChatName);
}

/// Returns the chat text of a WhatsApp export: the one chat entry of a zip
/// (no other entry is read), or [source] itself when it is a bare `.txt`.
///
/// Throws `corruptZip`, `encryptedZip`, `unsupportedZip`, `noChatInZip` or
/// `ambiguousChatInZip`.
Future<ByteSource> openWhatsAppExport(ByteSource source) async {
  if (!await ZipIndex.looksLikeZip(source)) return source;
  final index = await ZipIndex.read(source);
  return index.open(findWhatsAppChatEntry(index.entries));
}

/// Opens a WhatsApp export (zip or bare `.txt`) and parses the chat.
Future<WhatsAppChat> parseWhatsAppExport(
  ByteSource source, {
  DateOrder? dateOrder,
  DateTime? now,
  WaMessageCallback? onMessage,
  int Function(MessageKind kind, String text)? flagsFor,
}) async {
  final text = await openWhatsAppExport(source);
  return parseWhatsAppChat(
    text,
    dateOrder: dateOrder,
    now: now,
    onMessage: onMessage,
    flagsFor: flagsFor,
  );
}
