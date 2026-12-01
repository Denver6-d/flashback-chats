// Text normalisation shared by laugh detection and custom-word matching
// (docs/plan.md, sections 8.1 and 8.3). All functions work on UTF-16 code
// units; every character they care about is in the Basic Multilingual Plane.

import 'dart:typed_data';

const int _tatweel = 0x0640;
const int _heh = 0x0647;

/// Tatweel, Arabic diacritics and invisible formatting characters.
bool isIgnorable(int c) {
  if (c < 0x00AD) return false;
  if (c == 0x00AD || c == 0x061C || c == _tatweel || c == 0x0670) return true;
  if (c >= 0x064B && c <= 0x065F) return true; // harakat
  if (c >= 0x06D6 && c <= 0x06ED) {
    // Quranic annotation marks, except the letters U+06E5, U+06E6 and the
    // sign U+06E9.
    return c != 0x06E5 && c != 0x06E6 && c != 0x06E9;
  }
  if (c >= 0x200B && c <= 0x200F) return true; // zero-width, LRM, RLM
  if (c >= 0x202A && c <= 0x202E) return true; // embeddings
  if (c >= 0x2060 && c <= 0x2069) return true; // word joiner, isolates
  return c == 0xFEFF;
}

final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true);
final RegExp _digit = RegExp(r'\p{N}', unicode: true);
final Map<int, bool> _wordCharCache = {};
final Map<int, bool> _digitCache = {};

/// True for a letter or digit in any script (BMP). Surrogates, and so emoji,
/// are never word characters.
bool isWordChar(int c) {
  if (c < 0x80) {
    return (c >= 0x61 && c <= 0x7A) ||
        (c >= 0x30 && c <= 0x39) ||
        (c >= 0x41 && c <= 0x5A);
  }
  if (c >= 0x0621 && c <= 0x064A) return true; // Arabic letters
  if (c >= 0xD800 && c <= 0xDFFF) return false;
  return _wordCharCache[c] ??= _letterOrDigit.hasMatch(String.fromCharCode(c));
}

/// True for a letter (a word character that is not a digit).
bool isLetter(int c) {
  if (c < 0x80) {
    return (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A);
  }
  if (c >= 0x0621 && c <= 0x064A) return true;
  if (!isWordChar(c)) return false;
  return !(_digitCache[c] ??= _digit.hasMatch(String.fromCharCode(c)));
}

/// Lower-cases Latin, removes ignorable characters and maps the Heh variants
/// ھ (U+06BE) and ە (U+06D5) to ه. Used for laugh detection.
String normalizeForLaughs(String s) {
  var clean = true;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if ((c >= 0x41 && c <= 0x5A) ||
        c == 0x06BE ||
        c == 0x06D5 ||
        (c >= 0x00AD && isIgnorable(c))) {
      clean = false;
      break;
    }
  }
  if (clean) return s;
  final out = <int>[];
  for (var i = 0; i < s.length; i++) {
    var c = s.codeUnitAt(i);
    if (c >= 0x00AD && isIgnorable(c)) continue;
    if (c >= 0x41 && c <= 0x5A) {
      c += 0x20;
    } else if (c == 0x06BE || c == 0x06D5) {
      c = _heh;
    }
    out.add(c);
  }
  return String.fromCharCodes(out);
}

Uint16List _buffer = Uint16List(256);

/// Normalisation for custom-word matching (plan 8.3), applied identically to
/// the user's word and to message text:
///
/// 1. lower-case Latin letters;
/// 2. remove tatweel, Arabic diacritics and zero-width characters;
/// 3. fold أ إ آ ٱ → ا, ى → ي, ئ → ي, ؤ → و, ة → ه;
/// 4. drop standalone ء;
/// 5. collapse any letter repeated three or more times to one.
///
/// Returns [s] itself when nothing changes.
String normalizeForWords(String s) {
  // Lower-casing: ASCII is done inline below. Only text with letters of
  // other scripts (accented Latin, Greek, Cyrillic…) needs toLowerCase().
  var src = s;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c >= 0x00C0 &&
        !(c >= 0x0600 && c <= 0x06FF) &&
        !(c >= 0x2000 && c <= 0x206F) &&
        !(c >= 0xD800 && c <= 0xDFFF)) {
      src = s.toLowerCase();
      break;
    }
  }
  final n = src.length;
  if (_buffer.length < n) _buffer = Uint16List(n * 2);
  final out = _buffer;
  var len = 0;
  var changed = !identical(src, s);
  var run = 0; // length of the current run of one letter, as written to out
  var last = -1;
  for (var i = 0; i < n; i++) {
    var c = src.codeUnitAt(i);
    if (c < 0x80) {
      if (c >= 0x41 && c <= 0x5A) {
        c += 0x20;
        changed = true;
      }
    } else {
      if (c >= 0x00AD && isIgnorable(c)) {
        changed = true;
        continue;
      }
      switch (c) {
        case 0x0623 || 0x0625 || 0x0622 || 0x0671:
          c = 0x0627;
          changed = true;
        case 0x0649 || 0x0626:
          c = 0x064A;
          changed = true;
        case 0x0624:
          c = 0x0648;
          changed = true;
        case 0x0629:
          c = _heh;
          changed = true;
        case 0x0621:
          changed = true;
          continue;
      }
    }
    if (c == last && isLetter(c)) {
      run++;
      if (run == 3) {
        // A third repeat: keep a single copy of this letter from now on.
        len--;
        changed = true;
        continue;
      }
      if (run > 3) continue;
    } else {
      run = 1;
      last = c;
    }
    out[len++] = c;
  }
  return changed ? String.fromCharCodes(out, 0, len) : s;
}

/// Splits normalised text into tokens of letters and digits.
List<String> tokenize(String normalized) {
  final tokens = <String>[];
  var start = -1;
  for (var i = 0; i < normalized.length; i++) {
    if (isWordChar(normalized.codeUnitAt(i))) {
      if (start < 0) start = i;
    } else if (start >= 0) {
      tokens.add(normalized.substring(start, i));
      start = -1;
    }
  }
  if (start >= 0) tokens.add(normalized.substring(start));
  return tokens;
}
