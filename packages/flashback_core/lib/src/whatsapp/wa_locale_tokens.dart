// Exact body tokens WhatsApp writes, per platform and language.
//
// Source: docs/whatsapp-formats.md (verified on real phones, 1 Dec 2026).
// Entries marked UNVERIFIED come from public descriptions of the format and
// have not been seen in a verified export yet.
//
// Rule: match exact tokens only, never loose keywords. The iPhone Arabic
// sticker placeholder literally says "stickers deleted" (تم حذف الملصقات);
// a search for «حذف» would turn every sticker into a deleted message.
import '../model/message_kind.dart';

const int rlm = 0x200F;
const int lrm = 0x200E;
const String rlmChar = '\u{200F}';
const String lrmChar = '\u{200E}';

// ---------------------------------------------------------------- Android

/// Suffix of an attachment line: `<file name> (file attached)`.
const List<String> androidAttachedSuffixes = [
  ' (file attached)',
  ' (الملف مرفق)',
];

/// Whole first line (after one leading mark is removed), lower-cased.
const Map<String, MessageKind> androidExactTokens = {
  '<media omitted>': MessageKind.mediaUnknown,
  '<تم استبعاد الوسائط>': MessageKind.mediaUnknown,
  'you deleted this message': MessageKind.deleted,
  'لقد حذفت أنت هذه الرسالة': MessageKind.deleted,
  // UNVERIFIED: a message deleted by the other person, as seen on Android.
  'this message was deleted': MessageKind.deleted,
  'تم حذف هذه الرسالة': MessageKind.deleted,
  // Live location; an empty continuation line follows it.
  'live location shared': MessageKind.location,
  'تمت مشاركة الموقع المباشر': MessageKind.location,
};

/// Lower-cased prefixes of a location line.
const List<String> androidLocationPrefixes = [
  'location: https://maps.google.com/',
  'الموقع: https://maps.google.com/',
];

const List<String> androidEditedSuffixes = [
  ' <This message was edited>',
  ' <تم تعديل هذه الرسالة>',
];

// ----------------------------------------------------------------- iPhone

/// Body after the leading mark, lower-cased.
const Map<String, MessageKind> iphoneExactTokens = {
  'لم يتم إدراج الصورة': MessageKind.photo,
  'تم حذف الملصقات': MessageKind.sticker, // "stickers deleted" = a sticker
  'لم يتم إدراج المقاطع الصوتية': MessageKind.voice,
  'لم يتم إدراج الفيديوهات': MessageKind.video,
  'لم يتم إدراج صورة gif': MessageKind.gif,
  'لم يتم إدراج المستند': MessageKind.document,
  'لم يتم إدراج بطاقة جهة اتصال': MessageKind.contact,
  'تم حذف هذه الرسالة.': MessageKind.deleted,
  // UNVERIFIED: iPhone English.
  'image omitted': MessageKind.photo,
  'sticker omitted': MessageKind.sticker,
  'audio omitted': MessageKind.voice,
  'video omitted': MessageKind.video,
  'gif omitted': MessageKind.gif,
  'document omitted': MessageKind.document,
  'contact card omitted': MessageKind.contact,
  'this message was deleted.': MessageKind.deleted,
  'you deleted this message.': MessageKind.deleted,
};

/// Lower-cased prefixes (after the leading mark) of a location line.
const List<String> iphoneLocationPrefixes = [
  'موقع: https://maps.google.com/',
  'location: https://maps.google.com/', // UNVERIFIED
];

/// Lower-cased prefixes (after the leading mark) of a call line. The call type
/// is followed by `, <status>` on verified Arabic exports.
const List<String> iphoneCallPrefixes = [
  'مكالمة صوتية, ',
  'مكالمة صوتية تم إسكاتها, ',
  // UNVERIFIED below.
  'مكالمة فيديو',
  'voice call',
  'video call',
  'missed voice call',
  'missed video call',
  'silenced voice call',
  'silenced video call',
];

const List<String> iphoneEditedSuffixes = [
  ' \u{200F}<تم تعديل هذه الرسالة>',
  ' \u{200E}<This message was edited>', // UNVERIFIED
];

/// UNVERIFIED: iPhone export with media, `<attached: file name>`.
const String iphoneAttachedPrefix = '<attached: ';

// ------------------------------------------------------- group detection

/// Fragments of system lines that only appear in group chats (lower-cased):
/// created group, added, left, removed, changed the group name or icon.
/// English entries follow widely documented wording; Arabic entries are
/// UNVERIFIED. They are only ever matched against system lines (lines with no
/// sender), never against message text.
const List<String> groupSystemFragments = [
  // English
  'created group',
  'created this group',
  ' added ',
  'were added',
  ' added you',
  ' removed ',
  'were removed',
  'joined using this group',
  'changed the subject',
  'changed the group',
  "changed this group's",
  "deleted this group's",
  // Arabic (UNVERIFIED)
  'المجموعة',
  'أنشأ',
  'أضاف',
  'أضافك',
  'أزال',
  'أزالك',
  'غادر',
  'قام بإضافة',
  'قام بإزالة',
];

/// System lines that end with one of these (lower-cased) are group events:
/// "Khalid left", "Khalid Test left".
const List<String> groupSystemEndings = [' left', 'left the group'];
