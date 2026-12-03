// Does a message ask something? Used by the turn classifier (docs/plan.md,
// section 8.2): a question mark counts, but not one that is part of a link.
//
// Written as a plain scan, not one regular expression: the time grows in step
// with the length of the text, also for a long text without spaces.

/// A piece of text without spaces. The Arabic question mark is never part of
/// a link, so it ends a piece too.
final RegExp _piece = RegExp(r'[^\s؟]+');

/// True when [text] contains "?" or "؟" outside links.
bool asksQuestion(String text) {
  if (text.contains('؟')) return true;
  return text.contains('?') && withoutLinks(text).contains('?');
}

/// [text] without its links: addresses with a scheme ("https://…"), with
/// "www.", or a bare domain followed by a path or a query
/// ("youtube.com/watch?v=x"). Punctuation after a link belongs to the
/// sentence and stays: "…/reel/abc?" asks.
String withoutLinks(String text) => text.replaceAllMapped(_piece, (m) {
      final piece = m[0]!;
      final start = _linkStart(piece);
      if (start < 0) return piece;
      var end = piece.length;
      while (end > start && '?!.,;:)]'.contains(piece[end - 1])) {
        end--;
      }
      return '${piece.substring(0, start)} ${piece.substring(end)}';
    });

/// Where a link begins in [piece], or -1. A link runs to the piece's end.
int _linkStart(String piece) {
  final scheme = piece.indexOf('://');
  if (scheme > 0) return _hostStart(piece, scheme);
  final www = piece.toLowerCase().indexOf('www.');
  if (www >= 0) return www;
  for (var i = 1; i < piece.length; i++) {
    final c = piece.codeUnitAt(i);
    if (c != _slash && !(c == _question && _isQuery(piece, i + 1))) continue;
    final start = _hostStart(piece, i);
    if (_isDomain(piece, start, i)) return start;
  }
  return -1;
}

const int _slash = 0x2F, _question = 0x3F, _dot = 0x2E, _dash = 0x2D;

bool _isLetter(int c) => (c | 0x20) >= 0x61 && (c | 0x20) <= 0x7A;
bool _isWord(int c) => _isLetter(c) || (c >= 0x30 && c <= 0x39);

/// The first of the address characters that end just before [end].
int _hostStart(String piece, int end) {
  var i = end;
  while (i > 0) {
    final c = piece.codeUnitAt(i - 1);
    if (!_isWord(c) && c != _dot && c != _dash) break;
    i--;
  }
  return i;
}

/// `name=` at [at]: the start of a query.
bool _isQuery(String piece, int at) {
  var i = at;
  while (i < piece.length) {
    final c = piece.codeUnitAt(i);
    if (!_isWord(c) && c != 0x5F) break;
    i++;
  }
  return i > at && i < piece.length && piece[i] == '=';
}

/// A name, a dot and an ending of at least two letters.
bool _isDomain(String piece, int start, int end) {
  var dot = end - 1;
  while (dot >= start && _isLetter(piece.codeUnitAt(dot))) {
    dot--;
  }
  return dot > start &&
      end - dot > 2 &&
      piece.codeUnitAt(dot) == _dot &&
      _isWord(piece.codeUnitAt(dot - 1));
}
