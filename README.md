# Flashback Chats · فلاش باك

**The story of one chat, in numbers:** Wrapped-style stats for a single WhatsApp or Instagram conversation between two people, on one shareable 9:16 card, analysed entirely on your own device.

**[Open the website](https://flashback-chats.pages.dev)** · try it without a file: **[Instagram sample](https://flashback-chats.pages.dev/?demo=instagram)** · **[WhatsApp sample](https://flashback-chats.pages.dev/?demo=whatsapp)** · **[Download for Android (APK)](https://github.com/Denver6-d/flashback-chats/releases/latest)** · [العربية ↓](#بالعربية)

The Android app needs Android 7 or newer. It is installed from outside the Play Store, and it asks for no permissions.

<p>
  <img src="docs/media/phone-home-en.png" alt="Home screen on a phone: two sources and two sample chips" width="24%">
  <img src="docs/media/phone-instagram-tile-en.png" alt="Instagram sample: the details of the fastest-reply tile in a bottom sheet" width="24%">
  <img src="docs/media/phone-whatsapp-en.png" alt="WhatsApp sample: the result card" width="24%">
</p>
<p>
  <img src="docs/media/desktop-home-en.png" alt="Home screen on a desktop page" width="49%">
  <img src="docs/media/desktop-instagram-tile-en.png" alt="Instagram sample on a desktop page: the card with a tile selected and its details beside it" width="49%">
</p>

Every chat on these screenshots is one of the two **sample chats** that ship with the app. They are invented by a generator (`tool/gen_demo.dart`).

It is one Flutter codebase: an Android app, and a website for iPhone users and laptops. The interface is in Arabic (right-to-left, the default) and English.

## Features

- **One card per chat.** Total messages and who wrote more; longest daily streak; laughs; who starts conversations; days without a message; a word of your choice; who replies faster (the share of replies within an hour).
- **Follows the source.** Instagram: reels sent, voice messages. WhatsApp: photos and stickers and voice messages when the export says which media was sent, otherwise all media together and the busiest day.
- **Every tile opens its details**: per-person numbers, dates, and sentences written by hand-made Arabic and English phrase builders (number and gender agreement included).
- **Periods:** last week, last month, last year or the whole chat, counted back from the last message in the export.
- **Share to story:** the card is exported as a 1080×1920 image through the system share sheet (Android, iPhone Safari) or saved as a file.
- **WhatsApp:** the `.zip` both phones export, or a bare `.txt`; on Android the export can be shared straight from WhatsApp into the app.
- **Instagram:** the `.zip` parts of "Export your information" (JSON), picked together; then one conversation from the list.
- **Three layouts on the website:** phone, a centred column from 481 px, and a desktop layout from 1024 px with the details in a pane beside the card, pointer and keyboard support.
- **Try a sample:** two bundled sample chats, on the home screen and behind `?demo=instagram` / `?demo=whatsapp`.

## Privacy

The app never needs your chat to leave your device, and the project is built so that this can be checked rather than believed.

- **All analysis happens on the device**: in a background isolate on Android, in a Web Worker on the website. There is no server and no account.
- **The Android app has no INTERNET permission.** The manifest removes it even if a plugin asks for it, and CI builds the release APK and fails unless its permission list matches an allow-list (`tool/check_apk_permissions.dart`).
- **The website loads only its own files.** A strict Content-Security-Policy (`app/web/_headers`: `default-src 'self'`, `connect-src 'self'`, no frames, no forms) makes the browser itself refuse any other host. Fonts, emoji fallback fonts and the CanvasKit renderer are self-hosted; no CDN, no service worker.
- **End-to-end tests prove it on the built site** (`e2e/tests/privacy.spec.js`, `instagram.spec.js`, `demo.spec.js`, Playwright in CI): every request of a whole session goes to the site's own origin; **zero requests after the first file is picked**, even across several chats in one visit (the page keeps one analysis worker for the whole visit, and the worker forgets each chat when you leave it); the flow completes with the network switched off after the page has loaded; no cookie, storage entry, cache or service worker is left behind.
- **No tracking code.** `tool/check_privacy.dart` fails CI if the lockfile contains an HTTP client, analytics, crash-reporting, ads or remote-font package, or if the source uses a network API.
- **Nothing is stored**, except the language a website visitor switches to. The only file the app writes is the card image you choose to share.
- **No private chats in the repository.** Test data is invented, plus sanitized exports of one throwaway test conversation between the developer's own phones, used to pin down the exact export formats. Every fixture folder says where its files come from, and CI enforces it (`tool/check_fixtures.dart`).

Honest notes:

- Like any website, the host (Cloudflare Pages) sees a visitor's IP address when the site's files load. No chat data is involved.
- On the free `pages.dev` address, Cloudflare adds two response headers of its own, `Report-To` and `NEL`, which ask Chromium-based browsers to report *failed page loads* to Cloudflare. `app/web/_headers` asks for them to be dropped, but on `pages.dev` they cannot be removed. Such a report holds the address of a file of the site and an error type, never chat content: a chat is not part of any address or request. Details in [`docs/deploy-cloudflare.md`](docs/deploy-cloudflare.md).
- "Try a sample" loads the sample file with one request to the site itself; the tests above cover it.
- One exception to "zero requests": if you cancel while a file is still being analysed, or the worker crashes, the page stops that worker. The next chat then loads the worker's script (`flashback_worker.js`) from the site once more. It is the same file every visitor loads, and the request carries no chat data.

## Architecture

```mermaid
flowchart LR
  F["Export file<br/>WhatsApp .zip / .txt<br/>Instagram .zip parts<br/>or a bundled sample"]
  subgraph BG["Off the UI thread: Dart isolate on Android, Web Worker on the web"]
    direction LR
    Z["Zip index reader<br/>central directory only,<br/>zip64, random access"]
    P["Parser<br/>WhatsApp or Instagram"]
    T["MessageTable<br/>typed columns"]
    S["Stats engine<br/>and turn classifier"]
    Z --> P --> T --> S
  end
  C["Summary card<br/>tiles, details, PNG export"]
  F --> Z
  S -- "names, counts, dates<br/>(never message text)" --> C
```

- `packages/flashback_core` is pure Dart: no Flutter, no `dart:io`, no web imports. The identical code runs in the Android isolate, in the Web Worker (compiled to JavaScript) and in plain `dart test` on the VM and in Chrome.
- The zip reader takes the central directory from the end of the file and then only the entries it needs, so a multi-gigabyte Instagram export is never loaded whole and media is never opened.
- Only small plain data crosses back to the UI: names, counts and dates.

## Tech stack

| | |
|---|---|
| App | Flutter (Android and web, CanvasKit), Dart; stock `Navigator` and `ChangeNotifier`, no state-management package |
| Core | Pure Dart package; `archive` for inflate, an own zip index reader on top |
| Web | Dedicated Web Worker built with `dart compile js`; `package:web` and `dart:js_interop`; Web Share API |
| Android | Dart isolate, system file picker and share sheet, a small Kotlin share receiver |
| Tests | `dart test` (VM and Chrome), `flutter test` with golden images, Playwright end-to-end tests |
| CI | GitHub Actions: privacy and fixture checks, all test suites, website build, release APK and permission check |
| Hosting | Cloudflare Pages (static files, deployed by hand) |

## Repository structure

```
packages/flashback_core    parsers, message table, stats (pure Dart)
packages/flashback_worker  the website's analysis Web Worker
app/                       Flutter app: screens, card, phrases (ar/en), platform services
app/assets/demo/           the two invented sample chats
app/web/_headers           the website's security headers
e2e/                       Playwright tests of the built website, including the privacy proof
tool/                      privacy, fixture and APK checks; website build; sample generator
docs/plan.md               product and technical plan, with every decision
docs/whatsapp-formats.md   WhatsApp export formats, verified on real phones
docs/instagram-formats.md  Instagram export format (structure only)
docs/design/               approved screen designs (reference only)
docs/deploy-cloudflare.md  deploying the website
docs/release-android.md    signing and releasing the Android app
docs/media/                screenshots of the sample chats, used on this page
```

## Build, test, deploy

Needs the Flutter SDK (CI uses 3.50.1), Node.js for the end-to-end tests, and the Android SDK for the APK.

```
flutter pub get                                         # once, from the repository root
dart run tool/check_privacy.dart
dart run tool/check_fixtures.dart
dart run tool/check_docs.dart                           # links and images of the docs
cd packages/flashback_core && dart test -p vm,chrome    # core
cd packages/flashback_worker && dart test -p chrome     # web worker
cd app && flutter analyze && flutter test               # app
dart run tool/build_web.dart                            # the website, into app/build/web
cd e2e && npm ci && npx playwright test                 # end-to-end and privacy tests
dart run tool/check_apk_permissions.dart                # release APK + permission check
dart run tool/gen_demo.dart                             # rewrites the two sample chats
```

- Golden images of the card are compared pixel-exactly on the CI's Linux runner only and skipped elsewhere; `.github/workflows/goldens.yml` regenerates them.
- Deploying the website: [`docs/deploy-cloudflare.md`](docs/deploy-cloudflare.md). Previewing it from a phone on the same Wi-Fi: [`docs/web-preview.md`](docs/web-preview.md).
- Releasing the Android app: [`docs/release-android.md`](docs/release-android.md). Releases are on [GitHub](https://github.com/Denver6-d/flashback-chats/releases), signed with the owner's key.

## Key technical decisions

The full reasoning is in [`docs/plan.md`](docs/plan.md); the export formats are in [`docs/whatsapp-formats.md`](docs/whatsapp-formats.md) and [`docs/instagram-formats.md`](docs/instagram-formats.md).

- **One pure-Dart core for every platform.** Flutter web has no background isolates, so the website runs the same core in a real Web Worker. If the worker cannot start, the site says so; it never parses on the page's thread.
- **Formats are inferred from the file, never assumed.** The same Android phone writes day-first dates in Arabic and month-first in English, so date order, clock and digits are sniffed per file. Message kinds are matched against exact tokens per locale: the iPhone Arabic sticker placeholder literally says "stickers deleted", and a keyword search would count every sticker as a deleted message.
- **An adaptive WhatsApp card.** Android exports without media carry no media types, so the card shows what the file can support instead of zeros.
- **Instagram's text encoding is repaired.** Exports write each UTF-8 byte as its own character; names and messages are decoded back.
- **Messages are stored as typed columns**, not objects, and message text is not kept after the pass that needs it.
- **One turn classifier** decides both who starts a conversation and who replies, with two constants (6 hours, 14 days) and a rule for unanswered questions.
- **The shared image can only contain the card.** It is captured from the card's own repaint boundary; hover, focus and selection marks are drawn outside it, and a test compares the image byte for byte across layouts.
- **Sample chats take the real path.** The bundled samples are export files; they go through the same worker, parser and stats engine as a picked file, and their expected numbers exist only in tests.

## Known limitations

- **One-to-one chats only.** Group chats are detected and politely refused, as are chats where only one person wrote.
- **WhatsApp formats verified on real phones:** Android in Arabic and English (with and without media) and iPhone in Arabic without media. iPhone in English, iPhone with media and 24-hour clocks are handled from invented examples and not yet confirmed.
- **Instagram:** the JSON export only (an HTML export is recognised and refused with instructions). A missing part at the old end of a long thread cannot be detected.
- **Non-Gregorian calendars** (for example Hijri dates) are refused with instructions.
- WhatsApp on Android exports GIFs as videos; an Android export without media cannot tell photos, stickers and voice notes apart.
- Times in WhatsApp exports have no time zone, so a gap across a daylight-saving change can be off by one hour.
- On the website, a name in a script other than Arabic or Latin (Chinese, for example) is drawn as boxes: the fonts for Arabic, Latin, emoji and symbols are self-hosted, and no other font is ever fetched.
- The Android app is not on the Play Store. Its releases are on [GitHub](https://github.com/Denver6-d/flashback-chats/releases), signed with the owner's key.

## License

The code is under the [MIT licence](LICENSE). The app and the website also ship fonts and libraries made by others (Rubik, Noto, Roboto, Material Icons, Flutter, CanvasKit). They keep their own licences, listed in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Instagram and WhatsApp are trademarks of Meta Platforms, Inc., named here only to identify the source of an export file; this project is not affiliated with or endorsed by Meta.

---

<div dir="rtl">

## بالعربية

**حكاية محادثة واحدة بالأرقام:** إحصاءات على طريقة «Wrapped» لمحادثة واحدة بين شخصين من واتساب أو إنستغرام، في بطاقة واحدة بقياس 9:16 تصلح للمشاركة، وكل التحليل يتم على جهازك.

**[افتح الموقع](https://flashback-chats.pages.dev)** · جرّب بلا ملف: **[مثال إنستغرام](https://flashback-chats.pages.dev/?demo=instagram)** · **[مثال واتساب](https://flashback-chats.pages.dev/?demo=whatsapp)** · **[نزّل لأندرويد (APK)](https://github.com/Denver6-d/flashback-chats/releases/latest)**

تطبيق أندرويد يحتاج Android 7 أو أحدث. يُثبَّت من خارج متجر Play، ولا يطلب أي صلاحية.

<p>
  <img src="docs/media/phone-home-ar.png" alt="الشاشة الرئيسية على الهاتف: مصدران ومثالان" width="24%">
  <img src="docs/media/phone-instagram-tile-ar.png" alt="مثال إنستغرام: تفاصيل خانة الأسرع ردًا" width="24%">
  <img src="docs/media/phone-whatsapp-ar.png" alt="مثال واتساب: بطاقة النتيجة" width="24%">
</p>
<p>
  <img src="docs/media/desktop-home-ar.png" alt="الشاشة الرئيسية على شاشة الحاسوب" width="49%">
  <img src="docs/media/desktop-instagram-tile-ar.png" alt="مثال إنستغرام على شاشة الحاسوب: البطاقة وخانة محددة وتفاصيلها بجانبها" width="49%">
</p>

كل محادثة في هذه الصور هي إحدى **المحادثتين التجريبيتين** المرفقتين بالتطبيق. هما مؤلَّفتان بمولّد (`tool/gen_demo.dart`).

المشروع شيفرة Flutter واحدة: تطبيق أندرويد، وموقع لمستخدمي آيفون والحواسيب. الواجهة بالعربية (من اليمين إلى اليسار، وهي الأصل) وبالإنجليزية.

### المزايا

- **بطاقة واحدة لكل محادثة.** مجموع الرسائل ومن كتب أكثر، أطول سلسلة أيام متتالية، الضحكات، من يبدأ الكلام، أيام الانقطاع، كلمة تختارها، ومن الأسرع ردًا (نسبة الردود خلال ساعة).
- **تتبع المصدر.** إنستغرام: الريلز المرسلة والرسائل الصوتية. واتساب: الصور والملصقات والرسائل الصوتية إذا بيّن الملف نوع الوسائط، وإلا فكل الوسائط معًا وأكثر يوم نشاطًا.
- **كل خانة تفتح تفاصيلها:** أرقام كل شخص، والتواريخ، وجمل تصوغها قوالب عربية وإنجليزية مكتوبة يدويًا (مع مطابقة العدد والتذكير والتأنيث).
- **الفترات:** آخر أسبوع، آخر شهر، آخر سنة أو كل المحادثة، محسوبة رجوعًا من آخر رسالة في الملف.
- **شارك في الستوري:** تُصدَّر البطاقة صورة بقياس 1080×1920 عبر نافذة المشاركة في النظام (أندرويد وسفاري على آيفون) أو تُحفظ ملفًا.
- **واتساب:** ملف `.zip` الذي يصدّره الهاتفان، أو ملف `.txt` وحده. وعلى أندرويد يمكن مشاركة الملف من واتساب إلى التطبيق مباشرة.
- **إنستغرام:** أجزاء `.zip` من «تصدير معلوماتك» (بصيغة JSON) تُختار معًا، ثم محادثة واحدة من القائمة.
- **ثلاثة تخطيطات في الموقع:** الهاتف، وعمود في الوسط من 481 بكسل، وتخطيط لشاشة الحاسوب من 1024 بكسل تظهر فيه التفاصيل بجانب البطاقة، مع دعم المؤشر ولوحة المفاتيح.
- **جرّب مثالًا:** محادثتان تجريبيتان مرفقتان، في الشاشة الرئيسية وعبر `?demo=instagram` و`?demo=whatsapp`.

### الخصوصية

لا يحتاج التطبيق إلى أن تغادر محادثتك جهازك، والمشروع مبني بحيث يمكن التحقق من ذلك لا تصديقه فقط.

- **كل التحليل يتم على الجهاز:** في isolate في الخلفية على أندرويد، وفي Web Worker في الموقع. لا خادم ولا حساب.
- **تطبيق أندرويد بلا صلاحية INTERNET.** ملف manifest يحذفها حتى لو طلبتها إضافة، ونظام CI يبني نسخة الإصدار APK ويفشل إن لم تطابق صلاحياتها قائمة مسموحة (`tool/check_apk_permissions.dart`).
- **الموقع يحمّل ملفاته هو فقط.** سياسة أمان محتوى صارمة (`app/web/_headers`: ‏`default-src 'self'` و`connect-src 'self'`، بلا إطارات ولا نماذج) تجعل المتصفح نفسه يرفض أي نطاق آخر. الخطوط وخطوط الإيموجي ومحرك الرسم CanvasKit كلها مستضافة في الموقع نفسه، بلا CDN وبلا service worker.
- **اختبارات شاملة تثبت ذلك على الموقع المبني** (`e2e/tests/privacy.spec.js` و`instagram.spec.js` و`demo.spec.js`، بأداة Playwright ضمن CI): كل طلب في الجلسة كلها يذهب إلى نطاق الموقع نفسه، **ولا طلب واحد بعد اختيار أول ملف**، حتى مع عدة محادثات في الزيارة نفسها (تُبقي الصفحة worker واحدًا للتحليل طوال الزيارة، وهو ينسى كل محادثة حين تغادرها)، وتكتمل الخطوات والشبكة مقطوعة بعد تحميل الصفحة، ولا يبقى كوكي ولا تخزين ولا cache ولا service worker.
- **لا شيفرة تتبّع.** الأداة `tool/check_privacy.dart` تُفشل CI إذا احتوى ملف القفل حزمة HTTP أو تحليلات أو تقارير أعطال أو إعلانات أو خطوط عن بُعد، أو إذا استعملت الشيفرة واجهة شبكة.
- **لا شيء يُخزَّن** سوى اللغة التي يختارها زائر الموقع. والملف الوحيد الذي يكتبه التطبيق هو صورة البطاقة التي تختار مشاركتها.
- **لا محادثات خاصة في المستودع.** بيانات الاختبار مؤلَّفة، ومعها تصديرات منقَّحة لمحادثة اختبار واحدة أُنشئت لهذا الغرض بين هاتفَي المطوّر لضبط صيغ الملفات بدقة. كل مجلد بيانات يذكر مصدر ملفاته، وCI يفرض ذلك (`tool/check_fixtures.dart`).

ملاحظات صريحة:

- مثل أي موقع، يرى المستضيف (Cloudflare Pages) عنوان IP للزائر عند تحميل ملفات الموقع. لا علاقة لذلك ببيانات المحادثة.
- على العنوان المجاني `pages.dev` تضيف Cloudflare ترويستين من عندها، `Report-To` و`NEL`، تطلبان من المتصفحات المبنية على Chromium إبلاغ Cloudflare عن *فشل تحميل الصفحة*. يطلب الملف `app/web/_headers` حذفهما، لكن ذلك غير ممكن على `pages.dev`. مثل هذا البلاغ يحمل عنوان ملف من ملفات الموقع ونوع الخطأ، ولا يحمل محتوى محادثة أبدًا: المحادثة ليست جزءًا من أي عنوان أو طلب. التفاصيل في [`docs/deploy-cloudflare.md`](docs/deploy-cloudflare.md).
- «جرّب مثالًا» يحمّل ملف المثال بطلب واحد إلى الموقع نفسه، والاختبارات أعلاه تشمله.
- استثناء وحيد من «ولا طلب واحد»: إذا ألغيت والملف ما زال قيد التحليل، أو تعطّل الـ worker، توقف الصفحة ذلك الـ worker، فتحمّل المحادثة التالية ملفه (`flashback_worker.js`) من الموقع مرة أخرى. هو الملف نفسه الذي يحمّله كل زائر، والطلب لا يحمل أي شيء من المحادثة.

### البنية

المخطط في القسم الإنجليزي أعلاه: الملف ← فهرس zip ← المحلِّل ← جدول الرسائل ← محرك الإحصاءات (كلها خارج خيط الواجهة: isolate على أندرويد و Web Worker في الموقع) ← البطاقة.

- الحزمة `packages/flashback_core` مكتوبة بلغة Dart وحدها: بلا Flutter وبلا `dart:io` وبلا مكتبات الويب. الشيفرة نفسها تعمل في isolate على أندرويد، وفي Web Worker (بعد تحويلها إلى JavaScript)، وفي اختبارات `dart test`.
- من ملف zip يُؤخذ الفهرس من آخره ثم المدخلات اللازمة فقط، فلا يُحمَّل ملف إنستغرام بحجم عدة غيغابايت كاملًا، ولا تُفتح الوسائط أبدًا.
- لا يعود إلى الواجهة إلا بيانات صغيرة: أسماء وأعداد وتواريخ.

### التقنيات

- **التطبيق:** Flutter (أندرويد والويب بمحرك CanvasKit) ولغة Dart، بـ`Navigator` و`ChangeNotifier` من دون حزمة لإدارة الحالة.
- **النواة:** حزمة Dart خالصة، تستعمل `archive` لفك الضغط وفوقها مفهرِس zip خاص.
- **الويب:** Web Worker مستقل يُبنى بـ`dart compile js`، و`package:web`، وواجهة Web Share.
- **أندرويد:** isolate، ومنتقي الملفات ونافذة المشاركة من النظام، ومستقبِل مشاركة صغير بلغة Kotlin.
- **الاختبارات:** `dart test` (على VM وعلى Chrome)، و`flutter test` مع صور مرجعية، واختبارات Playwright الشاملة.
- **CI:** ‏GitHub Actions: فحوص الخصوصية وبيانات الاختبار، كل مجموعات الاختبار، بناء الموقع، وبناء APK وفحص صلاحياته.
- **الاستضافة:** Cloudflare Pages (ملفات ثابتة تُنشر يدويًا).

### هيكل المستودع

</div>

```
packages/flashback_core    المحلِّلات وجدول الرسائل والإحصاءات (Dart خالصة)
packages/flashback_worker  الـ Web Worker الذي يحلل في الموقع
app/                       تطبيق Flutter: الشاشات والبطاقة والعبارات وخدمات المنصة
app/assets/demo/           المحادثتان التجريبيتان المؤلَّفتان
app/web/_headers           ترويسات الأمان للموقع
e2e/                       اختبارات Playwright للموقع المبني، ومنها إثبات الخصوصية
tool/                      فحوص الخصوصية والبيانات و APK، وبناء الموقع، ومولّد الأمثلة
docs/                      الخطة، وصيغ الملفات، والتصاميم، وطرق النشر والإصدار
```

<div dir="rtl">

### البناء والاختبار والنشر

يلزم Flutter SDK (يستعمل CI الإصدار 3.50.1)، و Node.js للاختبارات الشاملة، و Android SDK لبناء APK. الأوامر نفسها في القسم الإنجليزي أعلاه.

- الصور المرجعية للبطاقة تُقارَن بكسلًا ببكسل على Linux في CI فقط، وتُتخطّى في غيره.
- نشر الموقع: [`docs/deploy-cloudflare.md`](docs/deploy-cloudflare.md). ومعاينته من هاتف على الشبكة نفسها: [`docs/web-preview.md`](docs/web-preview.md).
- إصدار تطبيق أندرويد: [`docs/release-android.md`](docs/release-android.md). الإصدارات على [GitHub](https://github.com/Denver6-d/flashback-chats/releases)، موقّعة بمفتاح صاحب المشروع.

### أهم القرارات التقنية

الشرح الكامل في [`docs/plan.md`](docs/plan.md)، وصيغ الملفات في [`docs/whatsapp-formats.md`](docs/whatsapp-formats.md) و[`docs/instagram-formats.md`](docs/instagram-formats.md).

- **نواة Dart واحدة لكل المنصات.** لا توجد في Flutter على الويب isolates خلفية، فيشغّل الموقع النواة نفسها في Web Worker حقيقي. وإذا تعذّر تشغيله قال الموقع ذلك، ولا يحلل أبدًا على خيط الصفحة.
- **الصيغة تُستنتج من الملف ولا تُفترض.** هاتف أندرويد نفسه يكتب التاريخ باليوم أولًا بالعربية وبالشهر أولًا بالإنجليزية، فترتيب التاريخ ونظام الساعة والأرقام تُستنتج من كل ملف. وأنواع الرسائل تُطابَق بعبارات مضبوطة لكل لغة: عبارة الملصق في واتساب آيفون بالعربية تقول حرفيًا «تم حذف الملصقات»، ولو بُحث عن كلمة «حذف» لعُدّ كل ملصق رسالة محذوفة.
- **بطاقة واتساب متكيّفة.** تصدير أندرويد بلا وسائط لا يذكر نوع الوسائط، فتعرض البطاقة ما يسمح به الملف بدل الأصفار.
- **إصلاح ترميز نصوص إنستغرام.** الملف يكتب كل بايت من UTF-8 حرفًا مستقلًا، فتُعاد الأسماء والرسائل إلى أصلها.
- **الرسائل تُخزَّن أعمدة من الأرقام** لا كائنات، ولا يبقى نص الرسالة بعد المرور الذي يحتاجه.
- **مصنِّف واحد للأدوار** يقرر من يبدأ المحادثة ومن يرد، بثابتين (6 ساعات و14 يومًا) وقاعدة للأسئلة التي بقيت بلا جواب.
- **الصورة المشارَكة لا تحوي إلا البطاقة.** تُلتقط من حدّ الرسم الخاص بالبطاقة، وعلامات المؤشر والتحديد تُرسم خارجه، واختبار يقارن الصورة بايتًا ببايت بين التخطيطات.
- **المحادثات التجريبية تسلك الطريق الحقيقي.** هي ملفات تصدير، تمر بالـ worker والمحلِّل ومحرك الإحصاءات أنفسها كأي ملف مختار، وأرقامها المتوقعة لا توجد إلا في الاختبارات.

### حدود معروفة

- **محادثات بين شخصين فقط.** المحادثات الجماعية تُكتشف وتُرفض بلطف، وكذلك المحادثات التي كتب فيها طرف واحد.
- **صيغ واتساب المتحقَّق منها على هواتف حقيقية:** أندرويد بالعربية والإنجليزية (مع الوسائط وبدونها)، وآيفون بالعربية بدون وسائط. آيفون بالإنجليزية، وآيفون مع الوسائط، ونظام 24 ساعة مدعومة اعتمادًا على أمثلة مؤلَّفة ولم تتأكد بعد.
- **إنستغرام:** تصدير JSON فقط (تصدير HTML يُعرَف ويُرفض مع إرشادات). ولا يمكن اكتشاف جزء ناقص في الطرف القديم من محادثة طويلة.
- **التقاويم غير الميلادية** (كالهجري) تُرفض مع إرشادات.
- واتساب على أندرويد يصدّر صور GIF كفيديو، وتصدير أندرويد بلا وسائط لا يفرّق بين الصور والملصقات والرسائل الصوتية.
- أوقات واتساب بلا منطقة زمنية، فقد تختلف مدة فجوة تعبر تغيير التوقيت الصيفي بساعة.
- في الموقع يُرسم الاسم المكتوب بغير العربية واللاتينية (كالصينية) مربعات: خطوط العربية واللاتينية والإيموجي والرموز مستضافة في الموقع، ولا يُجلب أي خط آخر أبدًا.
- تطبيق أندرويد ليس في متجر Play. إصداراته على [GitHub](https://github.com/Denver6-d/flashback-chats/releases)، موقّعة بمفتاح صاحب المشروع.

### الترخيص

الشيفرة مرخّصة بـ [رخصة MIT](LICENSE). ويحمل التطبيق والموقع أيضًا خطوطًا ومكتبات من صنع غيرنا (Rubik و Noto و Roboto و Material Icons و Flutter و CanvasKit)، ولكلٍّ منها رخصته الخاصة، وهي مذكورة في [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

إنستغرام وواتساب علامتان تجاريتان لشركة Meta Platforms, Inc.، ويُذكر اسماهما هنا فقط لتعريف مصدر ملف التصدير؛ وهذا المشروع غير تابع لـ Meta ولا تعتمده.

</div>
