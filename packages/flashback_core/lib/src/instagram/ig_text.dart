import 'dart:convert';

/// Repairs Instagram's text (docs/instagram-formats.md, section 4).
///
/// The export writes each UTF-8 byte as its own character. The repair takes
/// every code unit as one byte and decodes the bytes as UTF-8. A string that
/// is not such a byte string, or whose bytes are not valid UTF-8, is returned
/// unchanged.
String fixMojibake(String s) {
  var ascii = true;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c > 0xFF) return s;
    if (c >= 0x80) ascii = false;
  }
  if (ascii) return s;
  try {
    return utf8.decode(latin1.encode(s));
  } on FormatException {
    return s;
  }
}
