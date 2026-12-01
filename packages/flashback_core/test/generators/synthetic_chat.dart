// Seeded generator of large SYNTHETIC WhatsApp chats, in the verified line
// formats of docs/whatsapp-formats.md. Everything is invented: names, text
// and timestamps come from a fixed word list and a random number generator.
import 'dart:math';

import 'package:flashback_core/flashback_core.dart';

enum SyntheticFormat {
  /// `12/1/26, 9:00⟦NNBSP⟧pm - Name: text` (month first, 2-digit year).
  androidEnglish,

  /// Arabic-Indic digits, day first, 4-digit year, RLM marks, Arabic comma.
  androidArabic,

  /// `[⟦RLM⟧12/1/26، 9:00:19⟦NBSP⟧م] Name: text` with seconds.
  iphoneArabic,
}

/// A generated chat and what a correct parser must find in it.
class SyntheticChat {
  SyntheticChat({
    required this.text,
    required this.rows,
    required this.kinds,
    required this.countablePerSender,
    required this.laughsPerSender,
    required this.firstMs,
    required this.lastMs,
    required this.participants,
  });

  final String text;

  /// Messages, system line excluded.
  final int rows;
  final Map<MessageKind, int> kinds;
  final List<int> countablePerSender;
  final List<int> laughsPerSender;
  final double firstMs;
  final double lastMs;
  final List<String> participants;
}

const _rlm = '\u{200F}';
const _nnbsp = '\u{202F}';
const _nbsp = '\u{A0}';
const _arComma = '\u{60C}';

// (text, contains a laugh)
const List<(String, bool)> _texts = [
  ('hello', false),
  ('how are you today', false),
  ('ok', false),
  ('see you later', false),
  ('good night', false),
  ('where are you', false),
  ('I am on my way', false),
  ('that sounds great', false),
  ('هلا', false),
  ('شلونك اليوم', false),
  ('تمام الحمد لله', false),
  ('وين رايح', false),
  ('صباح الخير', false),
  ('يا حبيبي تعال', false),
  ('ان شاء الله بكرة', false),
  ('خلصت الشغل وراجع للبيت', false),
  ('hahaha that is funny', true),
  ('lol ok', true),
  ('ههههههه', true),
  ('والله ههههه ما توقعت', true),
  ('😂😂', true),
  ('هاهاها', true),
];

/// Generates [messages] messages. The same [seed] gives the same chat on one
/// platform. With [withMedia] false, Android media lines are the untyped
/// "media omitted" token; iPhone placeholders are always typed.
SyntheticChat generateChat({
  required int messages,
  required SyntheticFormat format,
  int seed = 1,
  bool withMedia = true,
}) {
  final rnd = Random(seed);
  final android = format != SyntheticFormat.iphoneArabic;
  final names = ['Omar Test', 'سارة تجربة'];
  final sb = StringBuffer();
  final kinds = <MessageKind, int>{};
  final countable = [0, 0];
  final laughs = [0, 0];

  // Seconds since 1970-01-01, local wall clock. Starts on 1 Jan 2019, 08:00.
  var t = DateTime.utc(2019, 1, 1, 8).millisecondsSinceEpoch ~/ 1000;
  var sender = 0;
  var firstMs = 0.0, lastMs = 0.0;

  String arabicDigits(String s) => String.fromCharCodes([
        for (final c in s.codeUnits) c >= 0x30 && c <= 0x39 ? c + 0x630 : c
      ]);

  String header(int seconds, {required bool marked}) {
    final d = DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final mm = d.minute.toString().padLeft(2, '0');
    final ss = d.second.toString().padLeft(2, '0');
    final yy = (d.year % 100).toString().padLeft(2, '0');
    final pm = d.hour >= 12;
    switch (format) {
      case SyntheticFormat.androidEnglish:
        return '${d.month}/${d.day}/$yy, $h12:$mm$_nnbsp${pm ? 'pm' : 'am'} - ';
      case SyntheticFormat.androidArabic:
        final date = arabicDigits('${d.day}$_rlm/${d.month}$_rlm/${d.year}');
        final time = arabicDigits('$h12:$mm');
        return '$date$_arComma $time ${pm ? 'م' : 'ص'} - ';
      case SyntheticFormat.iphoneArabic:
        return '${marked ? _rlm : ''}[$_rlm${d.month}/${d.day}/$yy$_arComma '
            '$h12:$mm:$ss$_nbsp${pm ? 'م' : 'ص'}] ';
    }
  }

  // The "encrypted" notice.
  switch (format) {
    case SyntheticFormat.androidEnglish:
      sb.writeln('${header(t, marked: false)}Messages and calls are '
          'end-to-end encrypted. Only people in this chat can read, listen '
          'to, or share them. Learn more');
    case SyntheticFormat.androidArabic:
      sb.writeln('${header(t, marked: false)}$_rlmالرسائل والمكالمات مشفرة '
          'تمامًا بين الطرفين.');
    case SyntheticFormat.iphoneArabic:
      sb.writeln('${header(t, marked: false)}${names[0]}: $_rlmالرسائل '
          'والمكالمات مشفرة تمامًا بين الطرفين.');
  }

  String mediaBody(MessageKind kind, int n) {
    final id = n.toString().padLeft(4, '0');
    if (format == SyntheticFormat.iphoneArabic) {
      return switch (kind) {
        MessageKind.photo => '$_rlmلم يتم إدراج الصورة',
        MessageKind.sticker => '$_rlmتم حذف الملصقات',
        MessageKind.voice => '$_rlmلم يتم إدراج المقاطع الصوتية',
        _ => '$_rlmلم يتم إدراج الفيديوهات',
      };
    }
    final arabic = format == SyntheticFormat.androidArabic;
    if (!withMedia) return arabic ? '<تم استبعاد الوسائط>' : '<Media omitted>';
    final file = switch (kind) {
      MessageKind.photo => 'IMG-20190101-WA$id.jpg',
      MessageKind.sticker => 'STK-20190101-WA$id.webp',
      MessageKind.voice => 'PTT-20190101-WA$id.opus',
      _ => 'VID-20190101-WA$id.mp4',
    };
    return arabic ? '$_rlm$file (الملف مرفق)' : '$file (file attached)';
  }

  for (var i = 0; i < messages; i++) {
    // Time: mostly quick exchanges, sometimes hours, rarely days.
    final g = rnd.nextDouble();
    if (g < 0.80) {
      t += rnd.nextInt(120);
    } else if (g < 0.95) {
      t += 120 + rnd.nextInt(28 * 60);
    } else if (g < 0.995) {
      t += 3600 + rnd.nextInt(7 * 3600);
    } else {
      t += 86400 + rnd.nextInt(2 * 86400);
    }
    if (i < 2) {
      sender = i; // both people write at least once
    } else if (rnd.nextDouble() < 0.55) {
      sender = 1 - sender;
    }

    MessageKind kind;
    String body;
    var laugh = false;
    final k = i < 2 ? 0.0 : rnd.nextDouble();
    if (k < 0.82) {
      kind = MessageKind.text;
      final pick = _texts[rnd.nextInt(_texts.length)];
      body = pick.$1;
      laugh = pick.$2;
      if (rnd.nextDouble() < 0.03) body = '$body\n\nand a second line ';
    } else if (k < 0.96) {
      const media = [
        MessageKind.photo,
        MessageKind.photo,
        MessageKind.sticker,
        MessageKind.voice,
        MessageKind.video,
      ];
      kind = media[rnd.nextInt(media.length)];
      body = mediaBody(kind, i % 10000);
      if (android && !withMedia) kind = MessageKind.mediaUnknown;
    } else if (k < 0.98) {
      kind = MessageKind.deleted;
      body = switch (format) {
        SyntheticFormat.androidEnglish => 'You deleted this message',
        SyntheticFormat.androidArabic => '$_rlmلقد حذفت أنت هذه الرسالة',
        SyntheticFormat.iphoneArabic => '$_rlmتم حذف هذه الرسالة.',
      };
    } else if (android) {
      kind = MessageKind.blank; // a call or a view-once photo
      body = '';
    } else {
      kind = MessageKind.call;
      body = '$_rlmمكالمة صوتية, $_rlmلم يتم الرد';
    }

    // On the iPhone, lines with a non-text body start with an extra RLM.
    final marked = !android && kind.isMedia;
    sb
      ..write(header(t, marked: marked))
      ..write(names[sender])
      ..write(': ')
      ..writeln(body);

    kinds[kind] = (kinds[kind] ?? 0) + 1;
    if (kind.isCountable) countable[sender]++;
    if (laugh) laughs[sender]++;
    final stamped = (android ? t - t % 60 : t) * 1000.0;
    if (i == 0) firstMs = stamped;
    lastMs = stamped;
  }

  return SyntheticChat(
    text: sb.toString(),
    rows: messages,
    kinds: kinds,
    countablePerSender: countable,
    laughsPerSender: laughs,
    firstMs: firstMs,
    lastMs: lastMs,
    participants: names,
  );
}
