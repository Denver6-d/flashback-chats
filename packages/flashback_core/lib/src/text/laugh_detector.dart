import 'normalize.dart';

const int _heh = 0x0647;
const int _alef = 0x0627;
const int _kha = 0x062E;

const int _no = 0;
const int _yes = 1;
const int _retryNormalized = 2;

/// True when [text] contains at least one laugh (docs/plan.md, section 8.1):
///
/// - Arabic: ههه (3+), هاها (2+ repeats), خخخ (3+), after removing tatweel,
///   diacritics and zero-width characters. Two-letter هه does not count.
///   The Heh variants ھ and ە count as ه.
/// - Latin whole tokens: lol / lmao / lmfao with stretched letters, haha and
///   hehe with two or more repeats. A token is bounded by non-letters.
/// - Emoji: 😂 🤣 😆 😹 💀 😭 (owner decision: a single 😭 counts too).
///
/// This runs on every message, so it is a single hand-written scan with no
/// allocation in the common case.
bool containsLaugh(String text) {
  final r = _scan(text);
  if (r == _retryNormalized) return _scan(normalizeForLaughs(text)) == _yes;
  return r == _yes;
}

int _scan(String s) {
  final n = s.length;
  var hRun = 0, khRun = 0, pairs = 0;
  var pendingHeh = false; // the previous letter was ه, waiting for ا
  var sawIgnorable = false, sawLatinCandidate = false;
  var i = 0;
  while (i < n) {
    final c = s.codeUnitAt(i);

    if (c < 0x80) {
      hRun = khRun = pairs = 0;
      pendingHeh = false;
      final lc = c | 0x20;
      if (lc < 0x61 || lc > 0x7A) {
        i++;
        continue;
      }
      // A run of ASCII letters.
      var j = i + 1;
      while (j < n) {
        final d = s.codeUnitAt(j) | 0x20;
        if (d < 0x61 || d > 0x7A || s.codeUnitAt(j) >= 0x80) break;
        j++;
      }
      if ((lc == 0x6C || lc == 0x68) && j - i >= 2) {
        sawLatinCandidate = true;
        if (j - i >= 3 &&
            (i == 0 || !isLetter(s.codeUnitAt(i - 1))) &&
            (j == n || !isLetter(s.codeUnitAt(j))) &&
            _latinLaugh(s, i, j, lc)) {
          return _yes;
        }
      }
      i = j;
      continue;
    }

    if (c == _heh || c == 0x06BE || c == 0x06D5) {
      hRun++;
      if (hRun >= 3) return _yes;
      khRun = 0;
      if (pendingHeh) pairs = 0; // "هه…": the pair chain restarts here
      pendingHeh = true;
    } else if (c == _alef) {
      if (pendingHeh) {
        pairs++;
        if (pairs >= 2) return _yes;
      } else {
        pairs = 0;
      }
      pendingHeh = false;
      hRun = khRun = 0;
    } else if (c == _kha) {
      khRun++;
      if (khRun >= 3) return _yes;
      hRun = pairs = 0;
      pendingHeh = false;
    } else if (c == 0xD83D && i + 1 < n) {
      final d = s.codeUnitAt(i + 1);
      // 😂 U+1F602, 😆 U+1F606, 😹 U+1F639, 💀 U+1F480, 😭 U+1F62D
      if (d == 0xDE02 ||
          d == 0xDE06 ||
          d == 0xDE39 ||
          d == 0xDC80 ||
          d == 0xDE2D) {
        return _yes;
      }
      hRun = khRun = pairs = 0;
      pendingHeh = false;
    } else if (c == 0xD83E && i + 1 < n) {
      if (s.codeUnitAt(i + 1) == 0xDD23) return _yes; // 🤣 U+1F923
      hRun = khRun = pairs = 0;
      pendingHeh = false;
    } else if (c >= 0x00AD && isIgnorable(c)) {
      // Tatweel, diacritics, zero-width: as if they were not there.
      sawIgnorable = true;
    } else {
      hRun = khRun = pairs = 0;
      pendingHeh = false;
    }
    i++;
  }
  // An ignorable character may have split a Latin token ("lo<ZWSP>l");
  // only then is it worth building the normalised string.
  return sawIgnorable && sawLatinCandidate ? _retryNormalized : _no;
}

/// Index after the run of the letter [ch] (lower-case) starting at [i].
int _run(String s, int i, int end, int ch) {
  while (i < end && (s.codeUnitAt(i) | 0x20) == ch) {
    i++;
  }
  return i;
}

/// Whole-token match of `s[i, end)`, which is all ASCII letters and starts
/// with [first] ('l' or 'h', lower-case).
bool _latinLaugh(String s, int i, int end, int first) {
  if (first == 0x6C) {
    // l+ ...
    final a = _run(s, i, end, 0x6C);
    // lol: l+ o+ l+
    final o = _run(s, a, end, 0x6F);
    if (o > a) {
      final l = _run(s, o, end, 0x6C);
      if (l > o && l == end) return true;
    }
    // lmao / lmfao: l+ m+ f* a+ o+
    final m = _run(s, a, end, 0x6D);
    if (m == a) return false;
    final f = _run(s, m, end, 0x66);
    final aa = _run(s, f, end, 0x61);
    if (aa == f) return false;
    final oo = _run(s, aa, end, 0x6F);
    return oo > aa && oo == end;
  }
  return _repeats(s, i, end, 0x61) || _repeats(s, i, end, 0x65);
}

/// (h+ v+){2,} h*  where v is 'a' (haha) or 'e' (hehe).
bool _repeats(String s, int i, int end, int vowel) {
  var reps = 0;
  var k = i;
  while (true) {
    final h = _run(s, k, end, 0x68);
    if (h == k) return reps >= 2 && k == end;
    final v = _run(s, h, end, vowel);
    if (v == h) return reps >= 2 && h == end; // trailing h's
    reps++;
    k = v;
  }
}
