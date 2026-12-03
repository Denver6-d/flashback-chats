import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../platform/arabic_fallback_ranges.dart';
import '../platform/fallback_fonts.dart';
import 'typography.dart';

/// Lets a test behave like the website.
@visibleForTesting
bool? debugWebFonts;

/// True when [text] holds an Arabic-script letter that Rubik lacks (Kurdish
/// ڕ ڵ ێ ۆ ە ھ, for example).
bool needsArabicFallback(String text) {
  for (final c in text.runes) {
    if (c < arabicFallbackRanges.first.$1) continue;
    for (final (first, last) in arabicFallbackRanges) {
      if (c < first) break;
      if (c <= last) return true;
    }
  }
  return false;
}

/// The style for a text the user typed or that comes from the chat file: a
/// name, a nickname or the custom word.
///
/// Arabic letters join only inside one font. On the website a text with a
/// letter Rubik lacks is therefore drawn wholly in Noto Sans Arabic, not just
/// that letter. On Android the system chooses the fallback font.
TextStyle userTextStyle(String text, TextStyle style) {
  if (!(debugWebFonts ?? kIsWeb) || !needsArabicFallback(text)) return style;
  return style.copyWith(
    fontFamily: arabicFallbackFamily,
    fontFamilyFallback: [fbFontFamily, ...fallbackFontFamilies],
  );
}

/// The parts of a sentence that are user text: a name between Unicode isolates
/// or a word in quotation marks (see Phrases).
final RegExp _userParts = RegExp(
  '\u{2068}[^\u{2069}]*\u{2069}|«[^»]*»|“[^”]*”',
);

/// A [Text] of an app sentence that may contain user text, which gets its own
/// style where it needs one.
Text userSentence(
  String text, {
  Key? key,
  required TextStyle style,
  int? maxLines,
  TextOverflow? overflow,
}) {
  if (!(debugWebFonts ?? kIsWeb) || !needsArabicFallback(text)) {
    return Text(
      text,
      key: key,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
  final parts = <TextSpan>[];
  var at = 0;
  for (final m in _userParts.allMatches(text)) {
    if (m.start > at) parts.add(TextSpan(text: text.substring(at, m.start)));
    final part = m[0]!;
    parts.add(TextSpan(text: part, style: userTextStyle(part, style)));
    at = m.end;
  }
  if (at < text.length) parts.add(TextSpan(text: text.substring(at)));
  return Text.rich(
    TextSpan(children: parts),
    key: key,
    style: style,
    maxLines: maxLines,
    overflow: overflow,
  );
}

/// A text field's controller whose text is user text.
class UserTextController extends TextEditingController {
  UserTextController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) => super.buildTextSpan(
    context: context,
    style: style == null ? null : userTextStyle(text, style),
    withComposing: withComposing,
  );
}
