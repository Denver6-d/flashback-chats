// Generates the two sample chats that the app's "try a sample" opens
// (docs/plan.md, 3.7). Run from the repo root:
//   dart run tool/gen_demo.dart
//
// It writes
//   app/assets/demo/whatsapp_demo.zip   an Android, Arabic WhatsApp export
//                                       without media (docs/whatsapp-formats.md)
//   app/assets/demo/instagram_demo.zip  an Instagram export with one 1:1
//                                       thread (docs/instagram-formats.md)
//
// SYNTHETIC: every message is invented here, from fixed word lists and a
// seeded number generator. No real person, chat, phone number or address is
// in these files; the only links are reel links with made-up ids.
//
// The output is deterministic: the same code always writes the same bytes
// (app/test/demo_samples_test.dart compares them with the committed files).
// Nothing here uses the clock, the time zone or dart:math's Random.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show Deflate, getCrc32;

/// The two people of both samples, as written in the files.
const List<String> demoNames = ['المستخدم 1', 'المستخدم 2'];

/// The word the sample result counts: one of the two says it all the time.
const String demoWord = 'أسطورة';

const String whatsAppDemoPath = 'app/assets/demo/whatsapp_demo.zip';
const String instagramDemoPath = 'app/assets/demo/instagram_demo.zip';

/// The chat text inside the WhatsApp zip: the Android Arabic name, which
/// begins with a right-to-left mark.
const String whatsAppEntryName = '\u{200F}دردشة في واتساب مع المستخدم 2.txt';

/// The thread inside the Instagram zip.
const String instagramFolder = 'user2_1000200030004000';
const String instagramEntryName =
    'your_instagram_activity/messages/inbox/$instagramFolder/message_1.json';

void main() {
  final files = {
    whatsAppDemoPath: buildWhatsAppDemoZip(),
    instagramDemoPath: buildInstagramDemoZip(),
  };
  for (final MapEntry(key: path, value: bytes) in files.entries) {
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    stdout.writeln('$path: ${bytes.length} bytes');
  }
}

// --- the two samples ------------------------------------------------------------

Uint8List buildWhatsAppDemoZip() => _zip(
  whatsAppEntryName,
  utf8.encode(whatsAppDemoText()),
);

Uint8List buildInstagramDemoZip() => _zip(
  instagramEntryName,
  utf8.encode(instagramDemoJson()),
);

/// Four months from 1 Aug 2026, a morning and an evening conversation on
/// most days. The times are the phone's wall clock, to the minute.
String whatsAppDemoText() => _whatsAppText(
  _Chat(
    const _Config(
      seed: 20260801,
      firstDay: (2026, 8, 1),
      silentDays: {9, 22, 23, 24, 38, 39, 51, 82, 83, 84, 85, 101, 113},
      slots: [
        _Slot(startMin: 7 * 60 + 30, startMax: 9 * 60, limit: 13 * 60 + 10),
        _Slot(
          startMin: 19 * 60 + 15,
          startMax: 20 * 60 + 30,
          limit: 23 * 60 + 50,
        ),
      ],
      bothSlots: 0.72,
      exchangesMin: 3,
      exchangesMax: 5,
      slowBudget: 2,
      slowMaxMinutes: 85,
      stepMs: 60000,
      reelChance: [0, 0],
      photoChance: [0.07, 0.09],
      voiceChance: [0.04, 0.03],
      deletedChance: 0.004,
      editedChance: 0.012,
      // Questions asked late in the evening, answered the next time they
      // talk: the day before the three silent days gives the longest wait.
      lateAnswersBy2: {4, 21, 30, 44, 58, 66, 77, 93, 108},
      lateAnswersBy1: {15, 70},
      busiestDay: 63,
    ),
  ).generate(),
);

/// Four months from 20 Jul 2026, one long conversation a day. Every message
/// is between 08:30 and 13:00 UTC, so the days are the same in every time
/// zone from UTC-8 to UTC+11.
String instagramDemoJson() => _instagramJson(
  _Chat(
    const _Config(
      seed: 20260720,
      firstDay: (2026, 7, 20),
      silentDays: {6, 7, 19, 33, 34, 35, 60, 61, 88, 104, 105},
      slots: [
        _Slot(
          startMin: 8 * 60 + 30,
          startMax: 9 * 60 + 5,
          limit: 12 * 60 + 58,
        ),
      ],
      bothSlots: 1,
      exchangesMin: 6,
      exchangesMax: 10,
      slowBudget: 2,
      slowMaxMinutes: 74,
      stepMs: 1,
      reelChance: [0.09, 0.15],
      photoChance: [0.035, 0.03],
      voiceChance: [0.03, 0.045],
      deletedChance: 0,
      editedChance: 0,
      lateAnswersBy2: {5, 18, 32, 47, 59, 71, 87, 99},
      lateAnswersBy1: {25, 80},
      busiestDay: -1,
    ),
  ).generate(),
);

// --- the conversation model -----------------------------------------------------

enum _Kind { text, photo, voice, reel, deleted }

class _Msg {
  _Msg(this.sender, this.ms, this.kind, this.text);

  final int sender;

  /// Milliseconds since 1970: UTC for Instagram, the wall clock for WhatsApp.
  final int ms;
  final _Kind kind;
  String text;
  bool edited = false;
}

/// When a conversation of the day may begin, and when it must be over, in
/// minutes after midnight.
class _Slot {
  const _Slot({
    required this.startMin,
    required this.startMax,
    required this.limit,
  });

  final int startMin;
  final int startMax;
  final int limit;
}

class _Config {
  const _Config({
    required this.seed,
    required this.firstDay,
    required this.silentDays,
    required this.slots,
    required this.bothSlots,
    required this.exchangesMin,
    required this.exchangesMax,
    required this.slowBudget,
    required this.slowMaxMinutes,
    required this.stepMs,
    required this.reelChance,
    required this.photoChance,
    required this.voiceChance,
    required this.deletedChance,
    required this.editedChance,
    required this.lateAnswersBy2,
    required this.lateAnswersBy1,
    required this.busiestDay,
  });

  final int seed;
  final (int, int, int) firstDay;

  /// Days, counted from the first, without a message.
  final Set<int> silentDays;
  final List<_Slot> slots;

  /// The chance that a day has a conversation in every slot.
  final double bothSlots;
  final int exchangesMin;
  final int exchangesMax;

  /// How many of the second person's replies in one conversation may take
  /// more than an hour.
  final int slowBudget;
  final int slowMaxMinutes;

  /// Times are multiples of this: a minute for WhatsApp on Android.
  final int stepMs;

  /// Per person, the chance that a turn carries a reel, a photo, a voice
  /// note.
  final List<double> reelChance;
  final List<double> photoChance;
  final List<double> voiceChance;
  final double deletedChance;
  final double editedChance;

  /// Days that end with a question to the second (first) person, answered in
  /// the next conversation.
  final Set<int> lateAnswersBy2;
  final Set<int> lateAnswersBy1;

  /// A day with much more to say than any other; -1 for none.
  final int busiestDay;
}

const int _days = 120;
const int _minute = 60000;

/// A small linear congruential generator: the same numbers on every platform
/// and in every version of the SDK.
class _Rng {
  _Rng(int seed) : _state = seed & 0x7FFFFFFF;

  int _state;

  int _next() {
    _state = (_state * 1103515245 + 12345) & 0x7FFFFFFF;
    return _state >> 8;
  }

  /// 0 to [n] - 1.
  int below(int n) => _next() % n;

  /// [min] to [max], both included.
  int between(int min, int max) => min + below(max - min + 1);

  bool chance(double p) => below(100000) < (p * 100000).round();

  T pick<T>(List<T> list) => list[below(list.length)];
}

class _Chat {
  _Chat(this.c) : _rng = _Rng(c.seed);

  final _Config c;
  final _Rng _rng;
  final List<_Msg> _out = [];

  int _t = 0;
  int _last = -1;
  int _limit = 0;
  int _slowLeft = 0;
  int _exchange = 0;
  late final List<int> _order = _shuffled(_exchanges.length);

  List<int> _shuffled(int n) {
    final list = [for (var i = 0; i < n; i++) i];
    for (var i = n - 1; i > 0; i--) {
      final j = _rng.below(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
    return list;
  }

  List<_Msg> generate() {
    final (y, m, d) = c.firstDay;
    final first = DateTime.utc(y, m, d).millisecondsSinceEpoch;
    // The answer the next conversation has to begin with, and who gives it.
    (int, String)? pending;
    for (var day = 0; day < _days; day++) {
      if (c.silentDays.contains(day)) continue;
      final dayStart = first + day * 24 * 60 * _minute;
      final busiest = day == c.busiestDay;
      final slots = c.slots.length == 1 || busiest || _rng.chance(c.bothSlots)
          ? c.slots
          : [_rng.pick(c.slots)];
      for (final slot in slots) {
        final lastOfDay = slot == slots.last;
        final late2 = lastOfDay && c.lateAnswersBy2.contains(day);
        final late1 = lastOfDay && c.lateAnswersBy1.contains(day);
        pending = _conversation(
          dayStart,
          slot,
          answer: pending,
          busiest: busiest,
          askAtEnd: late2
              ? 1
              : late1
              ? 0
              : null,
        );
      }
    }
    return _out;
  }

  /// One conversation. Returns the answer that is still owed when it ends
  /// with a question to [askAtEnd].
  (int, String)? _conversation(
    int dayStart,
    _Slot slot, {
    required (int, String)? answer,
    required bool busiest,
    required int? askAtEnd,
  }) {
    _t = dayStart + _rng.between(slot.startMin, slot.startMax) * _minute;
    if (c.stepMs == 1) _t += _rng.below(_minute);
    _limit = dayStart + slot.limit * _minute;
    _last = -1;
    _slowLeft = busiest ? 0 : c.slowBudget;

    if (answer != null) {
      _turn(answer.$1, answer.$2);
    } else {
      // The second person opens more conversations than the first; the very
      // first message is the first person's.
      final starter = _out.isNotEmpty && _rng.chance(0.63) ? 1 : 0;
      final (hello, reply) = _rng.pick(_openers);
      _say(starter, _Kind.text, hello);
      _say(1 - starter, _Kind.text, reply, quick: true);
    }

    final count = busiest
        ? c.exchangesMax + 4
        : _rng.between(c.exchangesMin, c.exchangesMax);
    for (var i = 0; i < count; i++) {
      // Room for one more exchange and the goodbye before the limit.
      if (_t > _limit - 75 * _minute) break;
      final (prompt, response, follow) =
          _exchanges[_order[_exchange++ % _order.length]];
      final p = _rng.below(2);
      _turn(p, prompt);
      _turn(1 - p, response);
      if (follow != null) _turn(p, follow);
    }

    if (askAtEnd != null) {
      final (question, reply) = _rng.pick(_lateQuestions);
      _say(1 - askAtEnd, _Kind.text, question, quick: true);
      return (askAtEnd, reply);
    }
    final leaving = _rng.below(2);
    final (bye, byeToo) = _rng.pick(_closers);
    _say(leaving, _Kind.text, bye, quick: true);
    _say(1 - leaving, _Kind.text, byeToo, quick: true);
    return null;
  }

  /// What one person sends in a row: [text], and sometimes a laugh, the
  /// word, a short answer or something shared after it.
  void _turn(int who, String text) {
    _say(who, _Kind.text, text);
    if (_rng.chance(c.editedChance)) _out.last.edited = true;
    if (_rng.chance(who == 0 ? 0.27 : 0.15)) {
      _say(who, _Kind.text, _rng.pick(_laughs));
    }
    if (_rng.chance(who == 1 ? 0.21 : 0.04)) {
      _say(who, _Kind.text, _rng.pick(_wordLines));
    }
    if (_rng.chance(0.2)) _say(who, _Kind.text, _rng.pick(_short));
    if (_rng.chance(c.reelChance[who])) _say(who, _Kind.reel, '');
    if (_rng.chance(c.photoChance[who])) _say(who, _Kind.photo, '');
    if (_rng.chance(c.voiceChance[who])) _say(who, _Kind.voice, '');
    if (who == 0 && _rng.chance(c.deletedChance)) {
      _say(who, _Kind.deleted, '');
    }
  }

  void _say(int who, _Kind kind, String text, {bool quick = false}) {
    if (_last != -1) {
      final seconds = who == _last
          ? _rng.between(4, 45)
          : _replySeconds(who, quick: quick);
      _t += seconds * 1000;
      if (c.stepMs == 1) _t += _rng.below(1000);
    }
    final ms = _t - _t % c.stepMs;
    _out.add(_Msg(who, ms, kind, text));
    _last = who;
  }

  /// How long [who] takes to answer. The first person nearly always answers
  /// within minutes; the second one takes more than an hour now and then.
  int _replySeconds(int who, {required bool quick}) {
    final room = _t + (c.slowMaxMinutes + 60) * _minute <= _limit;
    if (!quick && room) {
      if (who == 1 && _slowLeft > 0 && _rng.chance(0.5)) {
        _slowLeft--;
        return _rng.between(62 * 60, c.slowMaxMinutes * 60);
      }
      if (who == 0 && _rng.chance(0.012)) {
        return _rng.between(62 * 60, c.slowMaxMinutes * 60);
      }
    }
    return who == 0
        ? (_rng.chance(0.8) ? _rng.between(5, 90) : _rng.between(120, 600))
        : (_rng.chance(0.6) ? _rng.between(10, 150) : _rng.between(180, 840));
  }
}

// --- what they say ---------------------------------------------------------------

const List<(String, String)> _openers = [
  ('صباح الخير', 'صباح النور'),
  ('هلا والله', 'هلا بيك'),
  ('شلونك اليوم؟', 'تمام الحمد لله'),
  ('وينك؟', 'موجود، شنو الأخبار'),
  ('مساء الخير', 'مساء النور'),
  ('شخبارك؟', 'كلشي زين الحمد لله'),
  ('صاحي؟', 'اي صاحي'),
  ('hi', 'hello'),
  ('السلام عليكم', 'وعليكم السلام'),
  ('يا هلا', 'هلا هلا'),
];

const List<(String, String)> _closers = [
  ('تصبح على خير', 'وانت من أهله'),
  ('يلا أشوفك باجر', 'أكيد، مع السلامة'),
  ('باي', 'باي باي'),
  ('good night', 'نوم العوافي'),
  ('يلا أروح هسه', 'الله وياك'),
  ('نكمل بعدين', 'تمام، على راحتك'),
  ('لازم أطلع هسه', 'ماشي، نحچي بعدين'),
];

/// A question at the end of a conversation, and the answer that comes the
/// next time they talk.
const List<(String, String)> _lateQuestions = [
  ('نطلع باجر العصر؟', 'اي تمام، العصر زين'),
  ('تجي ويانا للملعب يوم الجمعة؟', 'اي أكيد جاي'),
  ('خلصت الواجب مال باجر؟', 'خلصته، الحمد لله'),
  ('أجيب وياي شي باجر؟', 'لا تجيب شي، كلشي موجود'),
  ('شنو رأيك نغير موعد اللعب؟', 'ماشي، خلها بعد العشا'),
  ('تريد أرسل لك ملخص المحاضرة؟', 'اي يا ريت، شكرا'),
];

/// A line, the answer to it, and sometimes a last word by the first speaker.
const List<(String, String, String?)> _exchanges = [
  ('خلصت الشغل اليوم؟', 'اي خلصت قبل شوي، كان يوم طويل', 'الله يعطيك العافية'),
  ('شنو تغديت اليوم؟', 'دجاج ورز', 'أنا برغر كالعادة 😂'),
  ('شفت المباراة البارحة؟', 'اي شفتها، مباراة قوية', 'الشوط الثاني كان أحلى'),
  ('تجي نلعب اليوم بالليل؟', 'اي أكيد، بعد العشا', 'تمام، أنتظرك online'),
  ('خلصت التقرير؟', 'باقي لي صفحتين', 'good luck 💪'),
  ('الجو اليوم حار كلش', 'والله ما طلعت من البيت', 'أحسن شي سويته'),
  ('عندي امتحان باجر', 'بالتوفيق، أنت قدها', 'شكرا يا صديقي'),
  ('جربت المطعم الجديد؟', 'لسه، يقولون حلو', 'نروح له بالـ weekend'),
  ('شنو رأيك بالفيلم؟', 'حلو بس النهاية غريبة', 'نفس رأيي'),
  ('اشتريت هدفون جديدة', 'مبروك! شلون الصوت؟', 'ممتاز، والـ bass قوي'),
  ('القهوة اليوم كانت أحلى شي', 'من وين جبتها؟', 'من الكوفي اللي يم الجامعة'),
  ('متى نلتقي؟', 'الخميس زين', 'الخميس تمام، deal'),
  ('نزل update جديد للعبة', 'شفته، أضافوا خريطة جديدة', 'لازم نجربها اليوم'),
  ('تعبان اليوم', 'نام بدري وارتاح', 'إن شاء الله'),
  ('وصلت البيت؟', 'اي وصلت توني', 'الحمد لله على السلامة'),
  ('سويت رياضة اليوم؟', 'اي مشيت ساعة', 'عفية، أنا لسه كسلان'),
  ('الدوام باجر الساعة كم؟', 'الساعة ثمانية', 'أوكي، لا تتأخر'),
  ('شفت المسلسل الجديد؟', 'وصلت الحلقة الثالثة', 'لا تحرق علي الأحداث'),
  ('لابتوبي صار بطيء', 'سوّي له restart وجرّب', 'جربت، صار أحسن شوي'),
  ('نطلب بيتزا؟', 'اي، بس بدون زيتون', 'تم، الـ order بالطريق'),
  ('شنو خطتك للعطلة؟', 'أفكر أسافر كم يوم', 'حلوة الفكرة'),
  ('حفظت العرض مال باجر؟', 'نص ونص 😅', 'راح تبدع، لا تخاف'),
  ('الزحمة اليوم مو طبيعية', 'اي والله، تأخرت نص ساعة', null),
  ('تذكر الرحلة مال السنة الماضية؟', 'شلون أنساها، كانت أحلى أيام', 'لازم نعيدها'),
  ('خلص شحن الموبايل', 'وين الشاحن مالك؟', 'نسيته بالسيارة'),
  ('قريت الكتاب اللي كلت لك عليه؟', 'بديت بيه البارحة، حلو', 'كنت أعرف يعجبك'),
  ('الإنترنت ضعيف اليوم', 'عندي هم نفس الشي', 'يمكن صيانة'),
  ('فزت بالمباراة اليوم 😎', 'مبروك يا بطل', 'شكرا شكرا'),
  ('شنو أحسن لعبة جربتها هالسنة؟', 'صعب أختار، بس لعبة السباق ممتعة', null),
  ('تعال نذاكر سوا باجر', 'أوكي، بالمكتبة؟', 'اي، الساعة خمسة'),
  ('قائمة الأغراض:\nخبز\nحليب\nقهوة', 'وصلت، أجيبهم وياي', 'شكرا'),
  ('شلون كان الاجتماع؟', 'طويل بس مفيد', 'أهم شي خلص'),
  ('بديت أتعلم الطبخ', 'شنو أول طبخة؟', 'معكرونة، وطلعت زينة 😂'),
  ('الموبايل الجديد شلونه؟', 'الكاميرا مالته خرافية', 'لازم تصور لنا شي'),
  ('باجر عطلة؟', 'اي عطلة، الحمد لله', 'أخيرا نرتاح'),
  ('نسيت المفاتيح بالبيت', 'مو أول مرة 😂', 'والله صدك'),
  ('سجلت بالنادي', 'عفية عليك، من متى؟', 'من هذا الأسبوع'),
  ('الفريق مالنا خسر اليوم', 'لا تضوج، الجاية نفوز', 'إن شاء الله'),
  ('شنو تسوي هسه؟', 'أتفرج على فيديوهات', 'نفس الشي'),
  ('خلصت المشروع أخيرا', 'مبروك، تعبك ما راح', 'شكرا على المساعدة'),
];

/// Every one of these counts as a laugh (docs/plan.md, 8.1).
const List<String> _laughs = [
  'ههههههه',
  'هههههه والله',
  '😂😂😂',
  '😭😭',
  'lol',
  'هاهاها',
  'ههههه ما توقعت',
  '🤣🤣',
  'ضحكتني ههههه',
  'hahaha',
  'ههههههههه',
  '😂',
];

/// Each has [demoWord] in it exactly once.
const List<String> _wordLines = [
  'أسطورة',
  'يا أسطورة',
  'والله أسطورة',
  'أسطورة كالعادة',
  'هذا الشي أسطورة',
  'أنت أسطورة يا صديقي',
];

const List<String> _short = [
  'تمام',
  'أكيد',
  'صح كلامك',
  'اي والله',
  'ok',
  'ماشي',
  'حلو',
  'زين',
  'nice',
  'يلا',
  'فعلا',
  'بالضبط',
  '👍',
];

/// What stands under a shared reel: somebody else wrote it, so nothing in
/// it is ever counted.
const List<String> _reelTexts = [
  'أحلى لقطات الأسبوع',
  'طريقة سهلة لتحضير القهوة',
  'أهداف لا تُنسى',
  'نصائح للمذاكرة',
  'مقلب خفيف 😂',
  'أفكار لترتيب المكتب',
];

// --- WhatsApp, Android, Arabic, without media ------------------------------------

const String _rlm = '\u{200F}';
const String _waNotice =
    '$_rlmالرسائل والمكالمات مشفرة تمامًا بين الطرفين. ولا يمكن إلا للأشخاص '
    'المشاركين في هذه الدردشة قراءتها أو الاستماع إليها أو مشاركتها. '
    '*معرفة المزيد*';
const String _waMedia = '<تم استبعاد الوسائط>';
const String _waDeleted = '$_rlmلقد حذفت أنت هذه الرسالة';
const String _waEdited = ' <تم تعديل هذه الرسالة>';

String _arabicDigits(int n, {int width = 1}) => n
    .toString()
    .padLeft(width, '0')
    .replaceAllMapped(
      RegExp('[0-9]'),
      (m) => String.fromCharCode(0x660 + m[0]!.codeUnitAt(0) - 0x30),
    );

/// `١⟦RLM⟧/١٢⟦RLM⟧/٢٠٢٦، ٩:٠٠ م`: day first, Arabic digits, 12 hours.
String _waTime(int ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '${_arabicDigits(t.day)}$_rlm/${_arabicDigits(t.month)}$_rlm/'
      '${_arabicDigits(t.year)}، ${_arabicDigits(hour)}:'
      '${_arabicDigits(t.minute, width: 2)} ${t.hour < 12 ? 'ص' : 'م'}';
}

String _whatsAppText(List<_Msg> messages) {
  final out = StringBuffer()
    ..write('${_waTime(messages.first.ms)} - $_waNotice\n');
  for (final m in messages) {
    final body = switch (m.kind) {
      _Kind.text => m.edited ? '${m.text}$_waEdited' : m.text,
      _Kind.deleted => _waDeleted,
      _Kind.photo || _Kind.voice || _Kind.reel => _waMedia,
    };
    out.write('${_waTime(m.ms)} - ${demoNames[m.sender]}: $body\n');
  }
  return out.toString();
}

// --- Instagram --------------------------------------------------------------------

/// Instagram writes each UTF-8 byte as a character of its own.
String _mojibake(String s) => latin1.decode(utf8.encode(s));

/// The first person made the export, so their shares read "you sent".
const String _igYouSent = 'لقد أرسلتَ مرفقًا.';
String _igTheySent(String name) =>
    'تم إرسال مرفق بواسطة \u{200F}\u{200E}$name\u{200E}\u{200F}.';

String _instagramJson(List<_Msg> messages) {
  const base = 'your_instagram_activity/messages/inbox/$instagramFolder';
  final list = <Map<String, Object?>>[];
  for (var i = 0; i < messages.length; i++) {
    final m = messages[i];
    final seconds = m.ms ~/ 1000;
    final name = demoNames[m.sender];
    list.add({
      'sender_name': _mojibake(name),
      'timestamp_ms': m.ms,
      ...switch (m.kind) {
        _Kind.text || _Kind.deleted => {'content': _mojibake(m.text)},
        _Kind.reel => {
          'content': _mojibake(m.sender == 0 ? _igYouSent : _igTheySent(name)),
          'share': {
            'link':
                'https://www.instagram.com/reel/'
                'DEMO${(i + 1).toString().padLeft(7, '0')}/',
            'share_text': _mojibake(_reelTexts[i % _reelTexts.length]),
          },
        },
        _Kind.photo => {
          'photos': [
            {
              'uri': '$base/photos/${1000000000 + i}.jpg',
              'creation_timestamp': seconds,
            },
          ],
        },
        _Kind.voice => {
          'audio_files': [
            {
              'uri': '$base/audio/audioclip-${seconds}000.mp4',
              'creation_timestamp': seconds,
            },
          ],
        },
      },
      // Now and then the other person reacted; reactions are not messages.
      if (m.kind == _Kind.text && i % 29 == 7)
        'reactions': [
          {
            'reaction': _mojibake(i % 2 == 0 ? '😂' : '👍'),
            'actor': _mojibake(demoNames[1 - m.sender]),
            'timestamp': seconds + 40,
          },
        ],
      'is_geoblocked_for_viewer': false,
      if (m.kind == _Kind.text) 'is_unsent_image_by_messenger_kid_parent': false,
    });
  }
  final json = const JsonEncoder.withIndent('  ').convert({
    'participants': [
      for (final name in demoNames) {'name': _mojibake(name)},
    ],
    // Newest first, as Instagram writes them.
    'messages': list.reversed.toList(),
    'title': _mojibake(demoNames[1]),
    'is_still_participant': true,
    'thread_path': 'inbox/$instagramFolder',
    'magic_words': <Object?>[],
  });
  // Everything above ASCII as \u00XX.
  return json.replaceAllMapped(
    RegExp('[\u{80}-\u{FF}]'),
    (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
  );
}

// --- zip ---------------------------------------------------------------------------

/// A zip with one deflated entry. The date is fixed (1 Dec 2026), so the
/// bytes depend on nothing but the content.
Uint8List _zip(String name, List<int> content) {
  final data = Uint8List.fromList(content);
  final nameBytes = utf8.encode(name);
  final packed = Deflate(data).getBytes();
  final crc = getCrc32(data);
  const dosDate = ((2026 - 1980) << 9) | (12 << 5) | 1;
  const utf8Names = 0x800;

  final out = BytesBuilder();
  void u16(int v) => out.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(int v) =>
      out.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  void sizesAndName() {
    u32(crc);
    u32(packed.length);
    u32(data.length);
    u16(nameBytes.length);
    u16(0); // extra field
  }

  // Local header and data.
  u32(0x04034b50);
  u16(20);
  u16(utf8Names);
  u16(8); // deflate
  u16(0); // time
  u16(dosDate);
  sizesAndName();
  out.add(nameBytes);
  out.add(packed);

  // Central directory.
  final directory = out.length;
  u32(0x02014b50);
  u16(20);
  u16(20);
  u16(utf8Names);
  u16(8);
  u16(0);
  u16(dosDate);
  sizesAndName();
  u16(0); // comment
  u16(0); // disk
  u16(0); // internal attributes
  u32(0); // external attributes
  u32(0); // offset of the local header
  out.add(nameBytes);
  final directoryLength = out.length - directory;

  // End of central directory.
  u32(0x06054b50);
  u16(0);
  u16(0);
  u16(1);
  u16(1);
  u32(directoryLength);
  u32(directory);
  u16(0);
  return out.toBytes();
}
