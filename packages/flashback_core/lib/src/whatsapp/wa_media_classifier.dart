import '../model/message_kind.dart';
import 'wa_header.dart';
import 'wa_locale_tokens.dart';

final RegExp _androidFile =
    RegExp(r'^(IMG|STK|PTT|AUD|VID|DOC)-[0-9]{8}-WA[0-9]+\.[A-Za-z0-9]+$');
final RegExp _iphoneFile = RegExp(
    r'^[0-9]+-(PHOTO|STICKER|AUDIO|VIDEO|GIF)-[0-9]{4}(-[0-9]{2}){5}\.[A-Za-z0-9]+$');
final RegExp _hasExtension = RegExp(r'\.[A-Za-z0-9]{1,8}$');

// Lengths of the exact tokens: a cheap filter before lower-casing a body and
// looking it up, since almost every message is ordinary text.
final Set<int> _androidTokenLengths = {
  for (final k in androidExactTokens.keys) k.length
};
final Set<int> _iphoneTokenLengths = {
  for (final k in iphoneExactTokens.keys) k.length
};

/// Classifies one message body with exact per-locale tokens.
///
/// Reusable: [classify] overwrites [kind] and [text].
class WaClassifier {
  MessageKind kind = MessageKind.text;

  /// User-typed text: the body of a text message (edit marker removed) or the
  /// caption of a media message. Empty for placeholders, file names and
  /// system lines.
  String text = '';

  void classify(WaStyle style, String body) {
    text = '';
    if (body.isEmpty) {
      kind = MessageKind.blank;
      return;
    }
    if (style == WaStyle.android) {
      _android(body);
    } else {
      _iphone(body);
    }
  }

  // -------------------------------------------------------------- Android

  void _android(String body) {
    final b = _stripSuffix(body, androidEditedSuffixes);
    final nl = _indexOfUnit(b, 0x0A);
    var first = nl < 0 ? b : b.substring(0, nl);
    if (first.isNotEmpty) {
      final c0 = first.codeUnitAt(0);
      if (c0 == rlm || c0 == lrm) first = first.substring(1);
    }

    // "<file name> (file attached)", caption on the following lines.
    if (first.endsWith(')')) {
      for (final suffix in androidAttachedSuffixes) {
        if (!first.endsWith(suffix)) continue;
        final name = first.substring(0, first.length - suffix.length);
        final k = _androidFileKind(name);
        if (k != null) {
          kind = k;
          if (k.isMedia && nl >= 0) {
            final caption = b.substring(nl + 1);
            if (caption.trim().isNotEmpty) text = caption;
          }
          return;
        }
      }
    }

    if (_androidTokenLengths.contains(first.length)) {
      final exact = androidExactTokens[first.toLowerCase()];
      if (exact != null) {
        kind = exact;
        return;
      }
    }
    if (first.isNotEmpty) {
      final c = first.codeUnitAt(0);
      // 'l', 'L' or Arabic alef: the only ways a location line can start.
      if ((c == 0x6C || c == 0x4C || c == 0x0627) &&
          _startsWithAny(first, androidLocationPrefixes)) {
        kind = MessageKind.location;
        return;
      }
    }

    kind = MessageKind.text;
    text = b;
  }

  MessageKind? _androidFileKind(String name) {
    final m = _androidFile.firstMatch(name);
    if (m != null) {
      return switch (m.group(1)!) {
        'IMG' => MessageKind.photo,
        'STK' => MessageKind.sticker,
        'PTT' => MessageKind.voice,
        'AUD' => MessageKind.audioFile,
        'VID' => MessageKind.video, // GIFs are VID- too: indistinguishable
        _ => MessageKind.document,
      };
    }
    if (name.toLowerCase().endsWith('.vcf')) return MessageKind.contact;
    if (_hasExtension.hasMatch(name)) return MessageKind.document;
    return null;
  }

  // --------------------------------------------------------------- iPhone

  void _iphone(String body) {
    final b = _stripSuffix(body, iphoneEditedSuffixes);
    final c0 = b.codeUnitAt(0);

    if (c0 == rlm || c0 == lrm) {
      // Non-text body: placeholder, location, call or system notice.
      final f = b.substring(1);
      final k = _iphoneToken(f);
      if (k != null) {
        kind = k;
        return;
      }
      final lower = f.length <= 200 ? f.toLowerCase() : f;
      if (_startsWithAny(lower, iphoneLocationPrefixes, lowered: true)) {
        kind = MessageKind.location;
        return;
      }
      if (_startsWithAny(lower, iphoneCallPrefixes, lowered: true)) {
        kind = MessageKind.call;
        return;
      }
      kind = MessageKind.system;
      return;
    }

    // "<caption> ⟦mark⟧<placeholder>" or "<file name> ⟦mark⟧<document token>".
    var i = b.length - 1;
    while (i > 0) {
      final u = b.codeUnitAt(i);
      if (u == rlm || u == lrm) break;
      i--;
    }
    if (i > 0) {
      final k = _iphoneToken(b.substring(i + 1));
      if (k != null && k.isMedia) {
        kind = k;
        if (k != MessageKind.document) {
          // For documents this position holds the original file name.
          final caption = b.substring(0, i).trimRight();
          if (caption.isNotEmpty) text = caption;
        }
        return;
      }
    }

    kind = MessageKind.text;
    text = b;
  }

  MessageKind? _iphoneToken(String f) {
    if (_iphoneTokenLengths.contains(f.length)) {
      final exact = iphoneExactTokens[f.toLowerCase()];
      if (exact != null) return exact;
    }
    if (f.startsWith(iphoneAttachedPrefix) && f.endsWith('>')) {
      final name = f.substring(iphoneAttachedPrefix.length, f.length - 1);
      final m = _iphoneFile.firstMatch(name);
      if (m != null) {
        return switch (m.group(1)!) {
          'PHOTO' => MessageKind.photo,
          'STICKER' => MessageKind.sticker,
          'AUDIO' => MessageKind.voice,
          'VIDEO' => MessageKind.video,
          _ => MessageKind.gif,
        };
      }
      if (name.toLowerCase().endsWith('.vcf')) return MessageKind.contact;
      return MessageKind.document;
    }
    return null;
  }

  // -------------------------------------------------------------- helpers

  static int _indexOfUnit(String s, int unit) {
    for (var i = 0; i < s.length; i++) {
      if (s.codeUnitAt(i) == unit) return i;
    }
    return -1;
  }

  static String _stripSuffix(String body, List<String> suffixes) {
    if (!body.endsWith('>')) return body;
    for (final s in suffixes) {
      if (body.endsWith(s)) return body.substring(0, body.length - s.length);
    }
    return body;
  }

  static bool _startsWithAny(String s, List<String> prefixes,
      {bool lowered = false}) {
    for (final p in prefixes) {
      if (s.length < p.length) continue;
      if (lowered) {
        if (s.startsWith(p)) return true;
      } else if (s.substring(0, p.length).toLowerCase() == p) {
        return true;
      }
    }
    return false;
  }
}

/// True when a system line can only come from a group chat.
bool isGroupSystemLine(String systemText) {
  final lower = systemText.toLowerCase().trimRight();
  for (final f in groupSystemFragments) {
    if (lower.contains(f)) return true;
  }
  for (final e in groupSystemEndings) {
    if (lower.endsWith(e)) return true;
  }
  return false;
}
