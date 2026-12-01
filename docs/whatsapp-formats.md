# WhatsApp export formats — verified on real phones (1 Dec 2026)

Source: one test conversation between an Android phone and an iPhone, exported 5 ways.
Fixtures: `packages/flashback_core/test/fixtures/whatsapp/` (see its MANIFEST.md).
Invisible characters are written as ⟦RLM⟧ (U+200F), ⟦NNBSP⟧ (U+202F), ⟦NBSP⟧ (U+00A0).
Everything here is VERIFIED unless marked [NOT YET VERIFIED].

## 1. What the user gets

| | Without media | With media |
|---|---|---|
| Android (both languages) | **A .zip** — the chat .txt + any shared contact cards (.vcf). NOT a bare .txt. | A .zip — the chat .txt + media files + .vcf |
| iPhone | A .zip named `WhatsApp Chat - <name>.zip` containing `_chat.txt` | [NOT YET VERIFIED] expected the same zip plus media |

Text file name inside the Android zip:
- English: `WhatsApp Chat with <name>.txt`
- Arabic: `⟦RLM⟧دردشة في واتساب مع <name>.txt` (Arabic file name, starts with RLM)

Consequence: the app must accept a zip on Android too, find the one chat text entry inside
(`_chat.txt`, `WhatsApp Chat with *.txt`, `*دردشة في واتساب مع*.txt`, or simply the only .txt),
and ignore every other entry without reading it.

Menu labels (needed for the WhatsApp guide screen):
- Android, Arabic UI: ⋮ → المزيد → **نقل الدردشة** (NOT "تصدير الدردشة") → «بلا وسائط» / «تضمين الوسائط»
- Android, English UI: ⋮ → More → Export chat → Without media / Include media
- iPhone, Arabic UI: tap the contact name → **تصدير الدردشة**
- The option can be hidden when "Advanced chat privacy" (خصوصية الدردشة المتقدمة) is on for the chat.

Encoding: UTF-8, no BOM, LF line endings (in all five files).

## 2. Header line formats

| Variant | Example | Notes |
|---|---|---|
| Android, Arabic | `١⟦RLM⟧/١٢⟦RLM⟧/٢٠٢٦، ٩:٠٠ م - Omar: هلا` | **Day first**, 4-digit year, Arabic-Indic digits, RLM after day and after month, Arabic comma `،`, 12h with `م`/`ص`, no seconds, ` - ` separator |
| Android, English | `12/1/26, 9:00⟦NNBSP⟧pm - Omar: هلا` | **Month first**, 2-digit year, ASCII digits, lowercase `am`/`pm` after NNBSP, no seconds |
| iPhone, Arabic | `[⟦RLM⟧12/1/26، 9:00:19⟦NBSP⟧م] عمر🥷🏻💞.: هلا` | **Month first**, 2-digit year, **Western digits even though the language is Arabic**, RLM right after `[`, Arabic comma, seconds, NBSP before `م` |
| iPhone, Arabic, non-text body | `⟦RLM⟧[⟦RLM⟧12/1/26، 9:01:08⟦NBSP⟧م] عمر🥷🏻💞.: ⟦RLM⟧لم يتم إدراج الصورة` | Extra RLM at the very start of the line AND at the start of the body |
| iPhone, English | [NOT YET VERIFIED] | expected `[12/1/26, 9:00:19 PM] Name: text` |

Key lesson: the SAME Android phone changes date order (D/M/YYYY ↔ M/D/YY) just by switching
WhatsApp's language. Date order must always be inferred from the file (plan §6.3 step 4).

System line at the top:
- Android: no sender — `<date> - ⟦RLM⟧الرسائل والمكالمات مشفرة تمامًا بين الطرفين. ...` / `<date> - Messages and calls are end-to-end encrypted. ...`
- iPhone: carries a sender name — `[<date>] Name: ⟦RLM⟧الرسائل والمكالمات مشفرة تمامًا بين الطرفين. ...`

## 3. Body tokens

| Meaning | Android Arabic | Android English | iPhone Arabic |
|---|---|---|---|
| Any media, without media | `<تم استبعاد الوسائط>` | `<Media omitted>` | (typed, see below) |
| Photo | `⟦RLM⟧IMG-YYYYMMDD-WA####.jpg (الملف مرفق)` | `IMG-…jpg (file attached)` | `⟦RLM⟧لم يتم إدراج الصورة` |
| Sticker | `⟦RLM⟧STK-…webp (الملف مرفق)` | `STK-…webp (file attached)` | `⟦RLM⟧تم حذف الملصقات` ⚠ |
| Voice note | `⟦RLM⟧PTT-…opus (الملف مرفق)` | `PTT-…opus (file attached)` | `⟦RLM⟧لم يتم إدراج المقاطع الصوتية` |
| Video | `⟦RLM⟧VID-…mp4 (الملف مرفق)` | `VID-…mp4 (file attached)` | `⟦RLM⟧لم يتم إدراج الفيديوهات` |
| GIF | `VID-…mp4` (indistinguishable from video) | same | `⟦RLM⟧لم يتم إدراج صورة GIF` |
| Document | `⟦RLM⟧DOC-…png (الملف مرفق)` | `DOC-… (file attached)` | `gymbro-1.png ⟦RLM⟧لم يتم إدراج المستند` (original file name first) |
| Contact card | `⟦RLM⟧خالد.vcf (الملف مرفق)` — also present WITHOUT media | `خالد.vcf (file attached)` | `⟦RLM⟧لم يتم إدراج بطاقة جهة اتصال` |
| Location | `⟦RLM⟧الموقع: https://maps.google.com/?q=…` | `location: https://maps.google.com/?q=…` | `⟦RLM⟧موقع: https://maps.google.com/?q=…` |
| Live location | `⟦RLM⟧تمت مشاركة الموقع المباشر` + an EMPTY continuation line | `live location shared` + empty line | appears as a normal `موقع: https://…` line |
| Deleted (by me) | `⟦RLM⟧لقد حذفت أنت هذه الرسالة` | `You deleted this message` | — |
| Deleted (seen by the other side) | [NOT YET VERIFIED] | [NOT YET VERIFIED] | `⟦RLM⟧تم حذف هذه الرسالة.` (with a final period) |
| Edited | text + ` <تم تعديل هذه الرسالة>` | text + ` <This message was edited>` | text + ` ⟦RLM⟧<تم تعديل هذه الرسالة>` |
| View-once photo | **empty body** (`Name: ` then nothing) | empty body | `⟦RLM⟧لم يتم إدراج الصورة` (looks like a normal photo) |
| Calls | **empty body** (indistinguishable from view-once) | empty body | `⟦RLM⟧مكالمة صوتية, ⟦RLM⟧لم يتم الرد` / `⟦RLM⟧مكالمة صوتية تم إسكاتها, ⟦RLM⟧وضع التركيز` / `⟦RLM⟧مكالمة صوتية, ⟦RLM⟧15 ثانية` (ASCII comma) |
| Caption on a photo | on the NEXT line after the attachment line (with media); LOST without media | same | BEFORE the placeholder on the same line: `فديتني تركي ⟦RLM⟧لم يتم إدراج الصورة` |
| Album (several photos at once) | [NOT YET VERIFIED] | [NOT YET VERIFIED] | an empty-body line first, then one placeholder line per item |

⚠ Trap: the iPhone Arabic sticker placeholder literally says "stickers deleted". A deleted-message
detector that looks for "حذف" would misclassify every sticker. Match exact tokens only.

Other facts:
- Media file-name dates are NOT the message date (a photo taken 28 Nov sent on 1 Dec is
  `IMG-20261128-…`), and the same file name can appear twice. Always use the header timestamp.
- `WA####` counters can repeat across types (`IMG-…-WA0004` and `VID-…-WA0004`).
- A file sent as a document keeps `DOC-` even if it is an image.
- Trailing spaces and empty continuation lines are real (multi-line messages, live location).

## 4. Names

- Android: the exporting user appears under their WhatsApp profile name (e.g. `Omar`), the other
  person under the saved contact name.
- iPhone: names are saved contact names and may contain emoji, trailing periods, and invisible
  combining marks at the start (`ًسارة💞.` starts with U+064B). Never trim or "normalise" a name
  when splitting sender from body; split at the first `": "` after the header.

## 5. Decisions that follow (for the plan)

1. Accept a zip on Android as well as on iPhone; read only the chat text entry.
2. Empty-body messages (Android view-once AND calls) are excluded from all counts.
3. iPhone calls (`مكالمة صوتية…`, `Voice call…`) are kind `call` and excluded.
4. Captions count as text for laughs and the custom word, and the message stays a media message.
5. Live location counts as location; its empty continuation line is not a new message.
6. Classification uses exact tokens per locale, never loose keyword search.
7. The WhatsApp guide must name the Android Arabic menu item «نقل الدردشة», and mention
   "Advanced chat privacy" when the export option is missing.

## 6. Still not verified

iPhone English; iPhone with media (`<attached: …>`); 24-hour clocks; Arabic-Indic digits on iPhone;
"deleted" as seen on Android by the other side; albums on Android; Hijri calendar; the message cap
on very long chats.
