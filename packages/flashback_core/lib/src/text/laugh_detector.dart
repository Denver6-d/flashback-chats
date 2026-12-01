import 'normalize.dart';

// Latin laughs, matched against one whole lower-case token (plan 8.1).
final RegExp _latinLaugh =
    RegExp(r'^(?:l+o+l+|l+m+f*a+o+|(?:h+a+){2,}h*|(?:h+e+){2,}h*)$');

// Arabic laughs anywhere in the normalised text: three or more ه,
// ها repeated at least twice, three or more خ.
final RegExp _arabicLaugh =
    RegExp('\u{647}{3,}|(?:\u{647}\u{627}){2,}|\u{62E}{3,}');

/// True when [text] contains at least one laugh (docs/plan.md, section 8.1):
///
/// - Arabic: ههه (3+), هاها (2+ repeats), خخخ (3+), after removing tatweel,
///   diacritics and zero-width characters. Two-letter هه does not count.
/// - Latin whole tokens: lol / lmao / lmfao with stretched letters, haha and
///   hehe with two or more repeats.
/// - Emoji: 😂 🤣 😆 😹 💀.
bool containsLaugh(String text) {
  var arabic = false, latin = false;
  final n = text.length;
  for (var i = 0; i < n; i++) {
    final c = text.codeUnitAt(i);
    if (c < 0x80) {
      if (c == 0x6C || c == 0x68 || c == 0x4C || c == 0x48) latin = true;
    } else if (c == 0x0647 || c == 0x062E || c == 0x06BE || c == 0x06D5) {
      arabic = true;
    } else if (c == 0xD83D && i + 1 < n) {
      final d = text.codeUnitAt(i + 1);
      // 😂 U+1F602, 😆 U+1F606, 😹 U+1F639, 💀 U+1F480
      if (d == 0xDE02 || d == 0xDE06 || d == 0xDE39 || d == 0xDC80) return true;
    } else if (c == 0xD83E && i + 1 < n) {
      if (text.codeUnitAt(i + 1) == 0xDD23) return true; // 🤣 U+1F923
    }
  }
  if (!arabic && !latin) return false;

  final s = normalizeForLaughs(text);
  if (arabic && _arabicLaugh.hasMatch(s)) return true;
  if (!latin) return false;

  // Whole tokens of ASCII letters whose neighbours are not letters.
  final m = s.length;
  var i = 0;
  while (i < m) {
    final c = s.codeUnitAt(i);
    if (c < 0x61 || c > 0x7A) {
      i++;
      continue;
    }
    var j = i + 1;
    while (j < m) {
      final d = s.codeUnitAt(j);
      if (d < 0x61 || d > 0x7A) break;
      j++;
    }
    if ((c == 0x6C || c == 0x68) &&
        j - i >= 3 &&
        (i == 0 || !isLetter(s.codeUnitAt(i - 1))) &&
        (j == m || !isLetter(s.codeUnitAt(j))) &&
        _latinLaugh.hasMatch(s.substring(i, j))) {
      return true;
    }
    i = j;
  }
  return false;
}
