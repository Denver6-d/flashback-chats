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

  /// Number of occurrences in [text]. Occurrences do not overlap.
  int count(String text) {
    if (text.isEmpty) return 0;
    final words = tokenize(normalizeForWords(text));
    final n = tokens.length;
    var hits = 0;
    var i = 0;
    while (i + n <= words.length) {
      if (_matchesAt(words, i)) {
        hits++;
        i += n;
      } else {
        i++;
      }
    }
    return hits;
  }

  bool _matchesAt(List<String> words, int i) {
    if (!_firstMatches(words[i])) return false;
    for (var k = 1; k < tokens.length; k++) {
      if (words[i + k] != tokens[k]) return false;
    }
    return true;
  }

  bool _firstMatches(String token) {
    final w = tokens.first;
    if (token == w) return true;
    if (!_arabic) return false;
    final extra = token.length - w.length;
    if (extra < 1 || extra > 2 || !token.endsWith(w)) return false;
    for (var k = 0; k < extra; k++) {
      if (!_isPrefixLetter(token.codeUnitAt(k))) return false;
    }
    return true;
  }

  // و ف ب ك ل
  static bool _isPrefixLetter(int c) =>
      c == 0x0648 || c == 0x0641 || c == 0x0628 || c == 0x0643 || c == 0x0644;
}
