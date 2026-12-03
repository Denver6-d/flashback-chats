/// What a line that Instagram itself wrote into `content` means.
enum IgSystemLine {
  /// «… sent an attachment»: the message is the attachment, never a text.
  attachment,

  /// A like or an emoji reaction: not a message.
  reaction,

  /// A call: not a message.
  call,
}

/// One exact line. `<NAME>` stands for any name, `<EMOJI>` for any emoji.
class IgTemplate {
  const IgTemplate(this.meaning, this.text, {this.verified = true});

  final IgSystemLine meaning;
  final String text;

  /// Seen in the owner's export (docs/instagram-formats.md, section 5). The
  /// others are the plain counterparts of verified lines.
  final bool verified;
}

/// Every known line. To support a new one, add it here: nothing else changes.
///
/// Invisible direction marks and spaces at both ends are removed before
/// comparing, so they are not written in the templates.
const List<IgTemplate> igTemplates = [
  IgTemplate(IgSystemLine.attachment, 'تم إرسال مرفق بواسطة <NAME>.'),
  IgTemplate(IgSystemLine.attachment, 'لقد أرسلتَ مرفقًا.'),
  IgTemplate(IgSystemLine.attachment, '<NAME> sent an attachment.',
      verified: false),
  IgTemplate(IgSystemLine.attachment, 'You sent an attachment.',
      verified: false),
  IgTemplate(IgSystemLine.reaction, 'Liked a message'),
  IgTemplate(IgSystemLine.reaction, 'Reacted <EMOJI> to your message'),
  IgTemplate(IgSystemLine.call, 'Audio call ended'),
  IgTemplate(IgSystemLine.call, 'Video chat ended'),
  IgTemplate(IgSystemLine.call, 'You missed an audio call'),
  IgTemplate(IgSystemLine.call, 'You missed a video chat'),
  IgTemplate(IgSystemLine.call, 'You started an audio call'),
  IgTemplate(IgSystemLine.call, 'You started a video chat', verified: false),
];

/// No system line is longer than this; longer contents are not compared.
const int _maxLine = 160;
const int _maxName = 100;

final RegExp _marks =
    RegExp('[\u{200E}\u{200F}\u{202A}-\u{202E}\u{2066}-\u{2069}]');

/// A template cut at its placeholder.
class _Cut {
  _Cut(this.meaning, String text)
      : before = text.contains('<') ? text.substring(0, text.indexOf('<')) : text,
        after = text.contains('>') ? text.substring(text.indexOf('>') + 1) : '',
        hasPlaceholder = text.contains('<'),
        isEmoji = text.contains('<EMOJI>');

  final IgSystemLine meaning;
  final String before;
  final String after;
  final bool hasPlaceholder;
  final bool isEmoji;

  bool matches(String line) {
    if (!hasPlaceholder) return line == before;
    if (line.length <= before.length + after.length ||
        !line.startsWith(before) ||
        !line.endsWith(after)) {
      return false;
    }
    final middle = line.substring(before.length, line.length - after.length);
    return isEmoji
        ? _isEmoji(middle)
        : middle.length <= _maxName &&
            !middle.contains('\n') &&
            middle.trim().isNotEmpty;
  }
}

final List<_Cut> _cuts = [
  for (final t in igTemplates) _Cut(t.meaning, t.text),
];

/// The meaning of [content] (already repaired) when Instagram wrote it, or
/// null for the user's own text.
IgSystemLine? igSystemLine(String content) {
  if (content.isEmpty || content.length > _maxLine) return null;
  // This runs on every message: the marks are only looked for where a line of
  // Instagram could have them, around the name of an attachment line.
  final line = content.endsWith('.')
      ? content.replaceAll(_marks, '').trim()
      : content.trim();
  for (final cut in _cuts) {
    if (cut.matches(line)) return cut.meaning;
  }
  return null;
}

/// Only symbols: no letter and no space ("Reacted badly to your message" is
/// something a person could type).
bool _isEmoji(String s) {
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    final lower = c | 0x20;
    if (lower >= 0x61 && lower <= 0x7A) return false;
    if (c >= 0x00C0 && c <= 0x08FF) return false; // Latin to Arabic letters
    if (c == 0x20 || c == 0x0A || c == 0xA0) return false;
  }
  return true;
}
