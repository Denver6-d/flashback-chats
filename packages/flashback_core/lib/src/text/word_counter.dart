import 'normalize.dart';

/// Counts a user-chosen word or short phrase in message text
/// (docs/plan.md, section 8.3).
///
/// Whole-token matching after [normalizeForWords]. An Arabic word also matches
/// with one or two attached prefix letters from و ف ب ك ل, so «وحبيبي» counts
/// for «حبيبي». In a phrase only the first token may carry a prefix.
class CustomWordMatcher {
  CustomWordMatcher._(this.tokens, this._arabic);

  static const int maxWords = 3;
  static const int maxChars = 30;

  /// The normalised tokens of the word or phrase.
  final List<String> tokens;
  final bool _arabic;

  /// Returns null when [input] has no letters or digits, or is longer than
  /// [maxWords] words or [maxChars] characters.
  static CustomWordMatcher? tryCreate(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty || trimmed.runes.length > maxChars) return null;
    final tokens = tokenize(normalizeForWords(trimmed));
    if (tokens.isEmpty || tokens.length > maxWords) return null;
    final first = tokens.first.codeUnitAt(0);
    return CustomWordMatcher._(tokens, first >= 0x0600 && first <= 0x06FF);
  }

  final List<int> _spans = []; // token start, end, start, end, …

  /// Number of occurrences in [text]. Occurrences do not overlap.
  int count(String text) {
    if (text.isEmpty) return 0;
    final s = normalizeForWords(text);
    final first = tokens.first;
    final single = tokens.length == 1;
    final spans = _spans..clear();
    var hits = 0;
    var start = -1;
    final n = s.length;
    for (var i = 0; i <= n; i++) {
      if (i < n && isWordChar(s.codeUnitAt(i))) {
        if (start < 0) start = i;
      } else if (start >= 0) {
        if (single) {
          if (_firstMatches(s, start, i, first)) hits++;
        } else {
          spans..add(start)..add(i);
        }
        start = -1;
      }
    }
    if (single) return hits;

    final count = tokens.length;
    final total = spans.length >> 1;
    var t = 0;
    while (t + count <= total) {
      var ok = _firstMatches(s, spans[2 * t], spans[2 * t + 1], first);
      for (var k = 1; ok && k < count; k++) {
        final a = spans[2 * (t + k)], b = spans[2 * (t + k) + 1];
        final w = tokens[k];
        ok = b - a == w.length && s.startsWith(w, a);
      }
      if (ok) {
        hits++;
        t += count;
      } else {
        t++;
      }
    }
    return hits;
  }

  /// True when the token `s[a, b)` is [w], or an Arabic [w] with one or two
  /// attached prefix letters.
  bool _firstMatches(String s, int a, int b, String w) {
    final extra = (b - a) - w.length;
    if (extra == 0) return s.startsWith(w, a);
    if (!_arabic || extra < 1 || extra > 2) return false;
    if (!s.startsWith(w, a + extra)) return false;
    for (var k = 0; k < extra; k++) {
      if (!_isPrefixLetter(s.codeUnitAt(a + k))) return false;
    }
    return true;
  }

  // و ف ب ك ل
  static bool _isPrefixLetter(int c) =>
      c == 0x0648 || c == 0x0641 || c == 0x0628 || c == 0x0643 || c == 0x0644;
}
