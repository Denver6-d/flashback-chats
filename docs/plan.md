# Flashback Chats (فلاش باك) — Plan

Status: plan only, written 1 Dec 2026; decisions recorded 1 Dec 2026 (section 14). No code exists yet.
Target: website (WhatsApp + Instagram) live before 31 Dec 2026. The Android app is published whenever a Google Play developer account exists, with no fixed date (section 13).

Conventions used in this document:

- **[TO VERIFY]** marks a fact taken from memory or third-party sources that must be confirmed before we rely on it.
- **Q1, Q2, …** point to the DECISIONS table in section 14 (the former open questions, now decided).
- Invisible characters are written as tokens: `⟦LRM⟧` = U+200E, `⟦RLM⟧` = U+200F, `⟦NNBSP⟧` = U+202F, `⟦NBSP⟧` = U+00A0, `⟦LRE⟧` = U+202A, `⟦PDF⟧` = U+202C.
- Every chat example below is invented. Names like Sara / Omar / سارة / عمر are placeholders.

---

## 1. Hard rules

1. No real chat export is ever searched for, opened, read, printed or copied on the development machine, by a person or by a tool. Tests and examples use only synthetic fixtures: ones we invent, plus the approved, sanitized fixtures from a throwaway test conversation between the developer's own phones (each such folder has a `MANIFEST.md` marked SYNTHETIC).
2. No analytics, no crash reporting, no network call that carries chat data. The app makes no network calls at all after its own static files load (web) and has no network permission (Android).
3. Chat content lives in memory only, for the duration of one analysis. Nothing is written to disk except the exported card image the user explicitly asks for.
4. One-to-one chats only. Groups, one-sided chats (only one person ever wrote) and non-Gregorian exports are detected and politely rejected.

Because of rule 1, real-world format details are confirmed by hand on a throwaway test chat on your own phones. WhatsApp was verified on 1 Dec 2026: the results are in `docs/whatsapp-formats.md` and the fixtures in `packages/flashback_core/test/fixtures/whatsapp/`. These fixtures are byte-exact and must never be edited or "cleaned"; `.gitattributes` stops git from converting them.

---

## 2. Product summary (as decided)

| Area | Decision |
|---|---|
| Platforms | Flutter Android app, and the same Flutter code built as a website, for iPhone users and, with a layout of its own, for laptops. No server. |
| Names | "Flashback Chats" (English) / "فلاش باك" (Arabic). |
| Sources | WhatsApp exported chat: the `.zip` that both Android and iPhone produce, or a bare `.txt` (only the chat text entry is read); on Android the export can also arrive directly from WhatsApp's share sheet. Instagram "Download your information" export (JSON). |
| Scope | One chat, two people. |
| Periods | Rolling 7 / 30 / 365 days ending on the last message in the export, or the whole chat; clamped to the chat's length. Card label «آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة», never a calendar year. |
| Setup | Names from the file or a nickname per side; he/she per side, always asked. |
| Result | One 9:16 summary card with tappable tiles, bottom sheets, a first-open count-up, and "Share to story" that exports only the card through the system share sheet. WhatsApp uses an adaptive card (section 6.6). Footer «اصنع فلاش باك لمحادثتك». |
| Languages | Arabic (RTL, default) and English. The website opens in Arabic for everyone, whatever the browser's language, and remembers a visitor's switch (decided 3 Dec 2026); the Android app follows the phone. Playful tone; Arabic in light Modern Standard close to everyday speech. Western digits 0–9 on the card. |
| Identity | Background `#0D0B1A`, text `#F6F3FF`, muted `#A49FBF`, surface `#1A1730`, lime `#C8F560`, pink `#FF4F8B`, violet `#6C4BFF` / `#8B6CFF`, font Rubik. |
| Minimum versions | Android 7 (API 24); iOS Safari 16.4+. |
| Order | WhatsApp complete first, then Instagram, then publish both together on the website before 31 Dec 2026. Android app when a Play developer account exists. |
| Code | Public GitHub repository under Denver6-d, created at M0. |

User flow:

1. Home: pick source, with **Instagram listed first, then WhatsApp**; language toggle. On Android the user can also arrive directly from WhatsApp's share sheet, which skips steps 2–3.
2. Guide: how to export. Instagram: steps plus a button to Meta Accounts Center (7.5). WhatsApp: per-platform menu names, including the Android Arabic «نقل الدردشة», and what to do when the option is missing (6.7).
3. Pick file(s).
4. Inspect (background): detect format; reject groups, one-sided chats and non-Gregorian exports; list Instagram conversations.
5. Instagram only: pick one conversation by name.
6. Setup: names or nicknames, he/she per side, period, custom word.
7. Analyze (background) with progress.
8. Result card, bottom sheets, share.

---

## 3. Architecture

### 3.1 Layers

```
┌──────────────────────────── Flutter app (Android + web) ────────────────────────────┐
│ features/  screens, card, sheets, animation, phrases (ar/en)                          │
│ platform/  picker · runner · share  (one interface each, Android + web implementations)│
└───────────────▲──────────────────────────────────────────────▲──────────────────────┘
                │ AnalysisRunner (events: progress / inspected / result / error)
   ┌────────────┴───────────┐                     ┌─────────────┴────────────┐
   │ Android: Dart isolate   │                     │ Web: dedicated Web Worker │
   └────────────▲───────────┘                     └─────────────▲────────────┘
                └───────────── same code ─────────────────────────┘
┌──────────────────────── flashback_core (pure Dart package) ─────────────────────────┐
│ ByteSource → zip index → source detector → parser (WhatsApp | Instagram)             │
│          → normalized MessageTable → stats engine → AnalysisResult (plain JSON)       │
└──────────────────────────────────────────────────────────────────────────────────────┘
```

`flashback_core` has no Flutter import, no `dart:io`, no `dart:html`/`package:web`, and no `dart:ui`. That is what lets the identical code run in an Android isolate, in a browser Web Worker, and in plain `dart test`.

### 3.2 Input abstraction

```dart
abstract class ByteSource {
  String get name;
  int get length;
  Future<Uint8List> read(int start, int end); // random access
}
```

- Android: backed by `RandomAccessFile` (implemented in the app, injected into core).
- Web: backed by `File.slice(start, end).arrayBuffer()` inside the worker.
- Tests: backed by an in-memory `Uint8List`.

Random access is the key to big zips: we read the zip's central directory from the tail, then only the few entries we need. Media bytes are never read.

### 3.3 Normalized message model

One model for both sources. Parsers produce it; the stats engine consumes only it.

```dart
enum ChatSource { whatsapp, instagram }

enum MessageKind {
  text, photo, sticker, video, gif, voice, audioFile, document,
  reel, postShare, otherShare, location, contact,
  mediaUnknown,   // WhatsApp "<Media omitted>" with no type information
  call, deleted, system,
  blank           // WhatsApp Android empty body: view-once photo or call (indistinguishable)
}

enum MediaTyping { full, partial, none } // how much media type info the export carried
```

Messages are stored column-wise, not as objects, so 1,000,000 messages cost about 14 MB:

| Column | Type | Meaning |
|---|---|---|
| `tMs` | `Float64List` | Local wall-clock time in ms (see 3.4). Not `Int64List`, which dart2js does not support. |
| `sender` | `Uint8List` | 0 or 1. |
| `kind` | `Uint8List` | `MessageKind` index. |
| `flags` | `Uint8List` | bit 0 = contains a laugh. |
| `wordHits` | `Uint16List` | Custom-word occurrences in this message (filled by the word pass). |

Message text is not retained after the pass that reads it. Changing the custom word triggers a second cheap streaming pass over the source, which the worker still holds a handle to.

Chat-level metadata: source, two participant names, first and last timestamp, `MediaTyping`, counts of skipped/unknown lines, and warnings (for example "export looks truncated").

### 3.4 Time

- WhatsApp timestamps are the exporting phone's wall-clock time with no zone. We keep them as naive local time.
- Instagram `timestamp_ms` is a UTC instant. It is converted once, at parse time, to the device's local wall-clock time through an injected converter (so tests are deterministic).
- All "day" logic uses `dayIndex = floor(tMs / 86 400 000)` on the naive value. Known inaccuracy: gap lengths across a daylight-saving change in WhatsApp exports can be off by one hour. Accepted and documented.

### 3.5 Two-phase protocol

The runner keeps a long-lived worker/isolate per session with a small JSON message protocol:

1. `inspect(files)` → detects the source, rejects groups/HTML exports, returns participants, date range, `MediaTyping`, and for Instagram the conversation list. For WhatsApp the full parse happens here and the `MessageTable` stays in the worker.
2. `selectConversation(id)` (Instagram) → parses that thread.
3. `analyze(period, customWord)` → computes stats from the table (milliseconds), runs the word pass, returns `AnalysisResult`.
4. `dispose` → frees everything. On Android the isolate ends. On the web the page keeps its one worker for the whole visit (`app/lib/platform/runner/worker_keeper.dart`) and sends it `reset`: the worker forgets the chat and its files, and serves the next chat. Starting a new worker would load its script again, a request after the pick. Only when a step is still running (the user cancelled) or the worker failed is it ended with `worker.terminate()`; the next chat then starts a new one, and that one request is documented in the README.

Only small JSON crosses the boundary: names, counts, and date lists. Chat text never reaches the UI thread.

### 3.6 App layer

- State: plain `ChangeNotifier` controllers and the stock `Navigator`. The app is a linear flow of about eight screens, so no state-management or routing package.
- Strings: `flutter_localizations` + ARB files for UI labels. Generated sentences (gender and number agreement) live in hand-written Dart phrase builders, one per language (section 8).
- Layouts (decided 4 Dec 2026; `widgets/app_layout.dart`). Only the website has more than one, by the width of the window in logical pixels; they are switched on by `AppServices.wideLayouts`.

  | Width | Layout |
  |---|---|
  | up to 480 | The phone. Android is always this, at every width: wider screens show a centred column of 480 on the dark backdrop (`widgets/phone_column.dart`). |
  | 481 to 1023 | The same single column of 480, but every screen fills the window with the app's base colour, so no column edge shows. Bottom sheets are 480 wide; what dims the page behind them covers all of it. |
  | 1024 and up | Desktop. Home: two columns, at most 1120 wide, in the middle (what the app is, how it works and the privacy note; the two sources), the language switch in the top corner. Conversation list: at most 760 wide, taller rows. Setup: 760, people and periods side by side. Guides and errors: 560; analysing: 340; all in the middle. Result: the card as tall as the window allows (460 to 820), and a details pane of 440 beside it. |

- Desktop result: a tile shows in the pane what its bottom sheet shows on a phone (`DetailContent` is the same widget). The pane starts with a hint; its header has save (filled), share (only where the browser can share files: `CardSharer.canShare`) and "another chat" (back to the start). A sheet that is open when the window becomes a desktop gives way to the pane.
- From 481 on, everything that can be tapped has a hand pointer, changes under the pointer, and has a ring when the keyboard is on it. On the card these marks and the selection are drawn **over** the card, outside the exported `RepaintBoundary` (`card_marks.dart`), so they can never be in the shared image; the tiles themselves draw nothing there. The exported image is byte-for-byte the same in every layout (tested).
- Card: a fixed 360×640 logical design canvas inside a `FittedBox`, wrapped in its own `RepaintBoundary`. Export captures that boundary at pixel ratio 3 → 1080×1920.

### 3.7 Sample chats: "try a sample" (decided 4 Dec 2026)

For a visitor without an export of their own. Under the two sources the home has «ما عندك ملف؟ جرّب مثالًا» with two chips, «مثال إنستغرام» then «مثال واتساب» ("No file? Try a sample", "Instagram sample", "WhatsApp sample"), in every layout and on Android.

- **The files** are two assets, `app/assets/demo/instagram_demo.zip` and `whatsapp_demo.zip`, written by `tool/gen_demo.dart` and committed. They are invented: fixed word lists and a number generator of its own with a fixed seed, so the same code always writes the same bytes (a test compares). Both are between «المستخدم 1» and «المستخدم 2», over four months, 3,000 to 5,000 messages, under 300 KB each. No real person, phone number or address; the only links are reel links with made-up ids (`instagram.com/reel/DEMO0000123/`).
  - WhatsApp: an Android export in Arabic without media, exactly as in `docs/whatsapp-formats.md`: one `.txt` with the Arabic file name inside a zip, Arabic digits, the media placeholder `<تم استبعاد الوسائط>`.
  - Instagram: `your_instagram_activity/messages/inbox/<folder>/message_1.json`, one 1:1 thread, newest first, every character above ASCII written as Instagram writes it (`docs/instagram-formats.md`). Every message is between 08:30 and 13:00 UTC, so the card is the same in every time zone from UTC−8 to UTC+11.
- **The same pipeline.** A chip loads the asset's bytes (`AppServices.loadSample`; on the website one request to the site itself) and hands them to the same runner as a picked file: the isolate on Android, the Web Worker on the website (`PickedFile.bytes`). The same parser and the same stats engine run. Nothing is precomputed, nothing in the stats engine knows about samples, and the expected numbers exist only in tests.
- **The flow** (`ChatFlow.openDemo`): chip → analysing screen (its usual rules: at least 3 seconds, real progress only) → card. No guide, no list of conversations, no setup: the period is the whole chat, the counted word is «أسطورة», both people are "he".
- **The card** of a sample has the badge «محادثة تجريبية» / "Sample chat" above the logo, inside the exported boundary, so it is in the saved and shared image too. The two people are shown in the app's language: «المستخدم 1 / 2», "User 1 / 2". The card of a real chat has no badge and is drawn exactly as before (`CardData.sampleLabel` is null; the goldens did not change).
- **Website link**: `?demo=instagram` or `?demo=whatsapp` opens that sample at once (`DemoLink`); any other value is ignored. Leaving the sample ("another chat", back, cancel) takes the query out of the address without loading the page again. Android has no such link.

---

## 4. Folder layout

```
flashback/
├─ docs/plan.md
├─ pubspec.yaml                      # pub workspace root
├─ packages/
│  └─ flashback_core/                # pure Dart
│     ├─ lib/src/
│     │  ├─ model/        message_kind.dart, message_table.dart, chat_meta.dart,
│     │  │                period.dart, analysis_result.dart, errors.dart
│     │  ├─ io/           byte_source.dart, chunked_utf8_lines.dart
│     │  ├─ zip/          zip_index.dart, zip_entry_reader.dart
│     │  ├─ detect/       source_detector.dart, group_detector.dart
│     │  ├─ whatsapp/     wa_sniffer.dart, wa_header.dart, wa_parser.dart,
│     │  │                wa_media_classifier.dart, wa_system_lines.dart, wa_locale_tokens.dart
│     │  ├─ instagram/    ig_export_index.dart, ig_thread_parser.dart,
│     │  │                ig_mojibake.dart, ig_kind_classifier.dart
│     │  ├─ text/         normalize.dart, laugh_detector.dart, word_counter.dart
│     │  ├─ stats/        period_window.dart, totals.dart, streak.dart,
│     │  │                conversation_starts.dart, silent_days.dart, most_active_day.dart,
│     │  │                fastest_replier.dart, card_variant.dart, stats_engine.dart
│     │  └─ session/      analysis_session.dart, protocol.dart
│     ├─ test/            unit tests + fixtures/ (synthetic only) + generators/
│     └─ tool/            gen_synthetic_chat.dart
├─ app/                              # Flutter (android + web)
│  ├─ lib/
│  │  ├─ main.dart, app.dart
│  │  ├─ theme/           colors.dart, typography.dart
│  │  ├─ l10n/            app_ar.arb, app_en.arb
│  │  ├─ phrases/         phrases.dart, phrases_ar.dart, phrases_en.dart, arabic_numbers.dart
│  │  ├─ platform/
│  │  │  ├─ picker/       source_picker.dart, _android.dart, _web.dart
│  │  │  ├─ runner/       analysis_runner.dart, isolate_runner.dart,
│  │  │  │                web_worker_runner.dart
│  │  │  └─ share/        card_sharer.dart, _android.dart, _web.dart
│  │  └─ features/        home/, guide_whatsapp/, guide_instagram/, pick_conversation/,
│  │                      unsupported_browser/, setup/, analyzing/, result/ (card, tiles, sheets, intro_animation, export)
│  ├─ worker/worker.dart             # web worker entry point (imports flashback_core only)
│  ├─ web/                index.html, _headers (CSP for Cloudflare Pages), flashback_worker.js (build output)
│  ├─ assets/fonts/       Rubik (bundled, OFL)
│  ├─ android/
│  ├─ test/               widget + golden tests
│  └─ integration_test/
├─ e2e/                              # Playwright: web privacy + smoke tests
└─ tool/                             # build_web script, check_privacy.dart, check_fixtures.dart, gen_demo.dart (3.7)
```

---

## 5. Packages

Versions are not pinned here; at M0 we take the latest stable of each and commit `pubspec.lock`. Every package below must be re-checked at M0 for web support and for manifest side effects.

| Need | Choice | Why | Notes |
|---|---|---|---|
| File picking, Android | `file_picker` | Mature, multi-select, extension filter, uses the system picker so no storage permission. | It copies the picked file into the app cache [TO VERIFY for the version we pin]. Fine for WhatsApp files. For multi-GB Instagram zips this doubles storage and takes time: see the spike in 9.3. We delete the cache copy in a `finally` block and again at startup. |
| File picking, web | Our own ~40-line `<input type="file" multiple>` wrapper using `package:web` | We need the browser's real `File` objects: they can be posted to a Web Worker with zero copy and read with `slice()`. Picker packages hide the `File` or load all bytes into memory. | `accept=".zip,.txt"`. |
| Receiving a shared export, Android (decided, Q3; built 2 Dec 2026) | Small Kotlin intent handler in `MainActivity` (no package) | Lets the user do "WhatsApp → Export chat → Flashback" with no file manager step. | `ACTION_SEND` for `application/zip`, `application/x-zip-compressed`, `application/octet-stream` and `text/plain`; the stream is copied to `cache/shared_import/` and handled like a picked file (deleted after the inspection, leftovers cleared at startup). No permission. Which MIME type WhatsApp uses [TO VERIFY on a phone]; add `*/*` only if it is missing from the share sheet. |
| Zip | `archive` (pure Dart) for inflate; our own small zip *index* reader on top of `ByteSource` | `archive` works on VM, web, and inside a worker. Our index reader (end-of-central-directory, zip64 records, central directory; about 200 lines) gives async random access on both platforms, so the whole zip is never loaded. | Entries we read are small text files. Possible later optimisation: the browser's native `DecompressionStream('deflate-raw')`. |
| Card → image | Flutter built-in `RepaintBoundary.toImage` + `toByteData(png)` | No package needed; works with CanvasKit on web and on Android. | |
| Share, Android + web | `share_plus` | Android: system share sheet (Instagram Stories, WhatsApp Status, etc.). Web: `navigator.share({files})`, which iOS Safari supports, with a download fallback. | Web requires the tap to still be "active", so the PNG is pre-rendered when the intro animation ends. In-app browsers that cannot share files get a "save image" fallback. |
| Open a URL | `url_launcher` | `launchUrl(..., mode: externalApplication)`: external browser on Android, new tab on web. | Does not need the INTERNET permission. |
| Localisation | `flutter_localizations`, `intl` | Standard; RTL handled by the framework. | |
| Web interop | `package:web`, `dart:js_interop` | First-party, works with both JS and Wasm builds. | |
| Font | Rubik files bundled as assets | Rubik covers Arabic and Latin. | **Not** `google_fonts`: it downloads fonts at runtime, which is a network call. |
| Tests | `test`, `flutter_test`, `integration_test`; Playwright (dev tool only) | Playwright drives Chromium and WebKit and can record every network request. | |

Deliberately not used: any HTTP client, Firebase, Sentry, analytics SDKs, `google_fonts`, ad SDKs. A CI check enforces this (section 10).

---

## 6. WhatsApp parser

Source of truth for formats: [`docs/whatsapp-formats.md`](whatsapp-formats.md), verified on real phones on 1 Dec 2026. It covers Android Arabic and English, with and without media, and iPhone Arabic without media. The five byte-exact fixtures in `packages/flashback_core/test/fixtures/whatsapp/` come from that throwaway test conversation, with names and coordinates sanitized (see its `MANIFEST.md`). Everything that is still unverified is listed in 6.8 and marked [TO VERIFY] below.

### 6.1 What the user hands us (verified)

| | Without media | With media |
|---|---|---|
| Android (Arabic and English) | **A `.zip`**: the chat `.txt` plus any shared contact cards (`.vcf`). Not a bare `.txt`. | A `.zip`: the chat `.txt` plus media files and `.vcf` files. |
| iPhone | A `.zip` named `WhatsApp Chat - <name>.zip` containing `_chat.txt`. | Expected to be the same zip plus media [TO VERIFY]. |

Finding the chat text entry inside the zip, in this order:

1. `_chat.txt` (iPhone);
2. `WhatsApp Chat with <name>.txt` (Android, English);
3. `⟦RLM⟧دردشة في واتساب مع <name>.txt` (Android, Arabic; the file name itself starts with RLM);
4. otherwise, the only `.txt` entry in the zip.

If several entries qualify and none matches rules 1–3, the app shows a friendly error. Every other entry (media, `.vcf`) is ignored and never inflated or read.

Decided (Q2, updated by the verification): the app accepts a zip on **both** platforms, and still accepts a bare `.txt` for users who unzip it themselves. On Android the share-target (Q3) receives the same zip from WhatsApp's share sheet.

Encoding (verified in all five fixtures): UTF-8, no BOM, LF line endings. The parser still tolerates a BOM and CRLF.

Export size limits reported by third-party guides: about 40,000 most recent messages without media and about 10,000 with media, truncated silently [TO VERIFY; no first-party page found]. If true, "whole chat" may not be the whole chat. We always show the real covered date range, and we warn when a chat starts abruptly at a suspiciously round message count.

### 6.2 Header lines (verified)

| Variant | Example | Notes |
|---|---|---|
| Android, Arabic | `١⟦RLM⟧/١٢⟦RLM⟧/٢٠٢٦، ٩:٠٠ م - Omar: هلا` | **Day first**, 4-digit year, Arabic-Indic digits, RLM after day and after month, Arabic comma `،`, 12-hour with `ص`/`م`, no seconds, ` - ` separator. |
| Android, English | `12/1/26, 9:00⟦NNBSP⟧pm - Omar: هلا` | **Month first**, 2-digit year, ASCII digits, lowercase `am`/`pm` after NNBSP, no seconds. |
| iPhone, Arabic | `[⟦RLM⟧12/1/26، 9:00:19⟦NBSP⟧م] عمر🥷🏻💞.: هلا` | **Month first**, 2-digit year, **Western digits although the language is Arabic**, RLM right after `[`, Arabic comma, seconds, NBSP before `م`. |
| iPhone, Arabic, non-text body | `⟦RLM⟧[⟦RLM⟧12/1/26، 9:01:08⟦NBSP⟧م] عمر🥷🏻💞.: ⟦RLM⟧لم يتم إدراج الصورة` | Extra RLM at the very start of the line **and** at the start of the body. |
| iPhone, English | expected `[12/1/26, 9:00:19 PM] Name: text` [TO VERIFY] | — |
| 24-hour clocks, Arabic-Indic digits on iPhone | [TO VERIFY] | The parser supports both anyway. |

**Date order depends on WhatsApp's language, not on the phone.** The same Android phone wrote D/M/YYYY in Arabic and M/D/YY in English. Date order is therefore always inferred from the file (6.3 step 4), never assumed from the platform or language.

System line at the top of the chat:

- Android, no sender: `<date> - ⟦RLM⟧الرسائل والمكالمات مشفرة تمامًا بين الطرفين. …` / `<date> - Messages and calls are end-to-end encrypted. …`
- iPhone, with a sender name: `[<date>] Name: ⟦RLM⟧الرسائل والمكالمات مشفرة تمامًا بين الطرفين. …`

An unsaved contact, whose sender is a phone number, has not been seen in a verified export yet; it is treated like any other name [TO VERIFY].

### 6.3 Parsing algorithm

1. **Decode** as UTF-8 in chunks (64–256 KB), strip a BOM if present, split on `\n`, and drop a trailing `\r`. Do **not** trim lines otherwise: trailing spaces and empty continuation lines are real data.
2. **Normalise the header region only** (the part before the sender): remove RLM/LRM, U+202A–U+202E, U+2066–U+2069 and U+FEFF; turn NNBSP and NBSP into a space; map Arabic-Indic (U+0660–0669) and Persian (U+06F0–06F9) digits to ASCII; map `،` to `,`. Sender names and bodies are left untouched.
3. **Sniff** the format from every header-looking line of the file (as built in M1, not only the first 200): Android dash style or iPhone bracket style by majority, 2- or 4-digit year, seconds present or not, 12/24-hour, and the AM/PM tokens (`am pm AM PM a.m. p.m. ص م`). The file is read **once**: messages are assembled during the same pass and only their times are filled in after the format is decided. A second pass happens only when some header-looking lines turn out to be message text (step 8), and for the custom word.
4. **Date order** (day/month ambiguity), in this order:
   1. A 4-digit first component means year-month-day.
   2. Any first component above 12 means day-first; any second component above 12 means month-first.
   3. Otherwise score each reading over the whole file: fewer backwards jumps wins, then the smaller total time span wins (the wrong reading makes consecutive days look like monthly jumps).
   4. If still tied (for example a chat that lies entirely within days 1–12 of one month), ask the user one question ("Is the first message on 5 January or 1 May?"). The answer is pre-selected from the verified formats: Android with Arabic-Indic digits and a 4-digit year → day-first; Android English and iPhone → month-first. These defaults come from one test device each, and region settings may change them.
5. **Header match**, a hand-written scanner rather than a regular expression (it runs on every line and is about twenty times faster), then field validation (month 1–12, hour range, and so on).
   - Android: `date, time[ am/pm|ص|م] - rest`
   - iPhone: `[optional RLM][date, time:ss[ AM/PM|ص|م]] rest`
6. **Sender split**: `rest` is split at the **first** `": "`. The sender is kept exactly as written; it is never trimmed or normalised during the split. iPhone saved-contact names can contain emoji, trailing periods and invisible combining marks at the start (`ًسارة💞.` starts with U+064B). No `": "` means a system line (Android). As built: always the first `": "`; a contact name that itself contains `": "` is shown cut at that point, which does not affect any count.
7. **Continuation lines**: any line that fails the header match, **including an empty line**, is appended to the previous message with `\n`. This covers multi-line messages, Android captions, and the empty line after an Android live location.
8. **Fake headers inside messages** (someone pasted a chat log). As built: the real messages form the longest non-decreasing chain of timestamps that starts at the file's first header; a header candidate more than a day earlier or later than its neighbours on that chain stays message text. This also handles pasted lines dated in the future, which must not swallow the messages after them. **Third senders:** the two people active on the most days (then with the most messages) are the chat. Any further name is a pasted block unless that person is *established* (at least 5 messages on at least 2 different days); its lines become text of the previous message and are counted in a `pastedLines` warning.
9. **Classify the body** (6.4) and write one row into the `MessageTable`.

### 6.4 Body classification (verified tokens)

**Rule: exact tokens per locale, never a loose keyword search** (see the sticker trap below). Matching runs on the body after removing one leading RLM/LRM; Latin tokens are case-insensitive. All tokens live in one table, `wa_locale_tokens.dart`, with one entry per platform and language.

| Meaning | Android Arabic | Android English | iPhone Arabic | Kind |
|---|---|---|---|---|
| Any media, export without media | `<تم استبعاد الوسائط>` | `<Media omitted>` | typed, see below | mediaUnknown |
| Photo | `IMG-YYYYMMDD-WA####.jpg (الملف مرفق)` | `IMG-….jpg (file attached)` | `لم يتم إدراج الصورة` | photo |
| Sticker | `STK-….webp (الملف مرفق)` | `STK-….webp (file attached)` | `تم حذف الملصقات` ⚠ | sticker |
| Voice note | `PTT-….opus (الملف مرفق)` | `PTT-….opus (file attached)` | `لم يتم إدراج المقاطع الصوتية` | voice |
| Video | `VID-….mp4 (الملف مرفق)` | `VID-….mp4 (file attached)` | `لم يتم إدراج الفيديوهات` | video |
| GIF | `VID-….mp4`, indistinguishable from video | same | `لم يتم إدراج صورة GIF` | video on Android, gif on iPhone |
| Document | `DOC-… (الملف مرفق)` | `DOC-… (file attached)` | `<original file name> ⟦RLM⟧لم يتم إدراج المستند` | document |
| Contact card | `<name>.vcf (الملف مرفق)`, also present **without** media | `<name>.vcf (file attached)` | `لم يتم إدراج بطاقة جهة اتصال` | contact |
| Location | `الموقع: https://maps.google.com/?q=…` | `location: https://maps.google.com/?q=…` | `موقع: https://maps.google.com/?q=…` | location |
| Live location | `تمت مشاركة الموقع المباشر` plus an empty continuation line | `live location shared` plus an empty line | a normal `موقع: https://…` line | location |
| Deleted by me | `لقد حذفت أنت هذه الرسالة` | `You deleted this message` | not observed | deleted |
| Deleted, seen by the other person | [TO VERIFY] | [TO VERIFY] | `تم حذف هذه الرسالة.` (with a final period) | deleted |
| Edited | suffix ` <تم تعديل هذه الرسالة>` | suffix ` <This message was edited>` | suffix ` ⟦RLM⟧<تم تعديل هذه الرسالة>` | suffix stripped; the rest is classified normally |
| Calls | **empty body** | **empty body** | `مكالمة صوتية, ⟦RLM⟧لم يتم الرد` / `مكالمة صوتية تم إسكاتها, ⟦RLM⟧وضع التركيز` / `مكالمة صوتية, ⟦RLM⟧15 ثانية` (ASCII comma) | blank on Android; call on iPhone |
| View-once photo | **empty body** | **empty body** | `لم يتم إدراج الصورة`, same as a normal photo | blank on Android; photo on iPhone |
| Anything else | | | | text |

Notes:

- Android Arabic body tokens start with RLM, which is removed before matching.
- File-name tokens (`IMG-`, `STK-`, `PTT-`, `VID-`, `DOC-`) are language-independent. A file sent as a document keeps `DOC-` even when it is an image, so it counts as a document.
- Dates inside media file names are **not** message dates (a photo taken 28 Nov and sent 1 Dec is `IMG-20261128-…`). The same file name can appear twice, and `WA####` counters repeat across types. Always use the header timestamp, and never de-duplicate by file name.
- iPhone call lines have the form `<call type>, <status>`. The call type is matched exactly at the start of the body. Video calls and English call lines (`Voice call…`) are [TO VERIFY].
- [TO VERIFY]: Android `AUD-` audio files (planned kind audioFile), whether iPhone separates voice notes from other audio, and iPhone with-media lines (`<attached: …>`).

⚠ **Sticker trap**: the iPhone Arabic sticker placeholder `تم حذف الملصقات` literally says "stickers deleted". A deleted-message detector that looked for «حذف» would mark every sticker as deleted. Exact-token matching prevents this, and a fixture test pins it.

**Empty bodies** (kind `blank`): on Android a sender line with nothing after `": "` is a view-once photo or a call, and the two cannot be told apart. These rows are excluded from every count (section 8). On iPhone an album starts with an empty-body line before one placeholder line per item; that line is also `blank`. Albums on Android are [TO VERIFY].

**Captions** (stored on the message; the message keeps its media kind):

- Android with media: the caption is on the next line(s) after the attachment line, so it arrives as continuation lines.
- Android without media: the caption is lost.
- iPhone: the caption comes **before** the placeholder on the same line, as in `فديتني تركي ⟦RLM⟧لم يتم إدراج الصورة`. The text before `⟦RLM⟧` + token is the caption.
- Exception: iPhone document lines put the **original file name** in that position (`gymbro-1.png ⟦RLM⟧لم يتم إدراج المستند`). For documents that text is a file name, not a caption, and it is not searched.
- Captions are searched for laughs and the custom word (section 8).

**System lines**: on Android, a line without a sender in any language. On iPhone, a line with a sender whose body starts with RLM and matches no known token, such as the encryption notice. Such lines are dropped and counted in diagnostics as masked shapes. Other iPhone system wordings (security-code changes and so on) are [TO VERIFY].

### 6.5 Other edge cases

| Case | Handling |
|---|---|
| Group chat | Rejected politely, only when (a) a group system line exists (created group, added, removed, left, changed the group name or icon; English and Arabic, Arabic wording [TO VERIFY]), or (b) a third sender is established: at least 5 messages on at least 2 different days. A third name below that is a pasted block from another chat and stays message text (6.3 step 8). A group where only two people ever spoke and no group system line survived cannot be told apart; accepted. |
| Only one sender (other side never wrote, or "Message yourself") | Rejected politely: "this chat needs two people" (Q14). |
| Names (verified) | Android shows the exporting user under their WhatsApp profile name and the other person under the saved contact name. iPhone shows saved contact names, which may contain emoji, trailing periods and leading combining marks. Names are kept byte-exact for matching and shown inside Unicode isolates; the setup screen always offers a nickname instead. |
| Non-Gregorian calendar on the phone (Hijri years 14xx, Buddhist 25xx) | Detected by year range [TO VERIFY that WhatsApp exports follow the device calendar]: the first message is before 2009 (WhatsApp did not exist; catches 4-digit Hijri years such as 1448) or more than 400 days in the future (catches 2-digit years such as 48 → 2048). Rejected politely (Q12) with instructions: switch the phone's calendar to Gregorian, export again, and pick the new file. |
| Out-of-order timestamps (clock changes) | File order is kept; negative gaps are clamped to zero. |
| Empty file, non-WhatsApp `.txt` | Sniffer finds fewer than N valid headers → "this does not look like a WhatsApp export". |
| Windows line endings, BOM | Not seen in verified exports; tolerated anyway (6.3 step 1). |
| Unknown lines | Counted, never shown. A developer-only diagnostic can print *masked shapes* (letters → `a`, digits → `9`) so a format problem can be reported without exposing content. |

### 6.6 KNOWN RISK — media types in WhatsApp exports (decided: option C, now verified)

What each platform writes (verified unless marked):

| | Without media | With media |
|---|---|---|
| **Android, Arabic and English** | One generic token for every media type: `<تم استبعاد الوسائط>` / `<Media omitted>`. No type information. Contact cards still appear as `.vcf` lines. | Typed by file name: `IMG-`, `STK-`, `PTT-`, `VID-` (GIFs too), `DOC-`. View-once photos and calls are empty bodies. Whether media missing from the phone still shows the generic token is [TO VERIFY]. |
| **iPhone, Arabic** | Typed placeholders for each kind (6.4). Type information survives. | [TO VERIFY] |
| **iPhone, English** | [TO VERIFY] | [TO VERIFY] |

What this means:

- iPhone exports keep enough information for "voice messages" and "photos + stickers" even without media.
- Android exports without media do not. That is the default export most Android users will make, and Android is our native app.
- Android exports with media are typed, except that GIFs count as videos.

Options:

| | Option | For | Against |
|---|---|---|---|
| A | Ask Android users to export **with media**; we read only the `.txt` and never open a media file. | Exact voice and photo+sticker counts where media is attached. | Export is slow and large for long chats. Old media may still be untyped. Users may feel uneasy handing photos to the app even though we do not read them. Possible 10,000-message cap. |
| B | **Merge**: on WhatsApp the pink tile becomes "media shared" (everything together) and the voice tile is replaced by a stat that needs no media types. | Works for every export. Simple guide ("Export chat → Without media"). | WhatsApp card differs from the decided design; no voice stat on WhatsApp. |
| C | **Adaptive**: the card follows what the file contains. Typed export (iPhone, or Android with media) → the decided tiles. Untyped export → option B's tiles. | Best result each file allows. | Two card variants to design and test; two Android users can get different cards. |
| D | Keep the decided tiles and show "—" for stats the file cannot support. | Least work. | Looks broken on the most common Android export. |
| E | Guess types from context. | — | Not reliable; rejected. |

**Decision (Q1): option C, adaptive card.** It applies to WhatsApp only; Instagram always uses its own card.

- *Media messages* = countable messages in the window of kind photo, sticker, video, gif, voice, audioFile, document or mediaUnknown. Location and contact are not media. `blank` rows are not countable, so they are not media either.
- *Typed ratio* = (media messages − mediaUnknown) / media messages.
- Typed ratio ≥ 90 % → **typed card**, the decided design: pink tile = photos + stickers, small tile = voice messages. This happens with iPhone exports and with Android exports made with media.
- Typed ratio < 90 % → **untyped card**:
  - The pink tile becomes **"media shared"**: all media messages, including mediaUnknown, with per-person split. Its sheet shows a one-line note that this export does not separate photos, stickers, videos and voice notes.
  - The voice tile is replaced by **"most active day"** (definition in section 8).
- No media messages in the window → typed card. Its zeros are truthful.
- The variant is decided per window (`card_variant.dart`), so changing the period can change the card. The parser still reports `MediaTyping` (full / partial / none) and every stat carries `available: true/false`.
- The WhatsApp guide (6.7) recommends "Without media" for speed. One line tells Android users that "Include media" unlocks the photos and voice tiles; we still read only the text.

Verification status: the M0 checklist was run on 1 Dec 2026 on your Android phone and iPhone. The results are in `docs/whatsapp-formats.md` and the fixtures. What remains is in 6.8.

### 6.7 WhatsApp guide screen

Steps shown to the user, per platform and language:

- **Android, Arabic UI**: ⋮ → المزيد → **«نقل الدردشة»** (it is *not* called «تصدير الدردشة» on Android) → «بلا وسائط» (recommended, faster) or «تضمين الوسائط».
- **Android, English UI**: ⋮ → More → **Export chat** → Without media / Include media.
- **iPhone, Arabic UI**: tap the contact's name → **«تصدير الدردشة»**. The English label (expected "Export Chat") is [TO VERIFY].
- Then pick the resulting zip as-is, without unzipping. On Android the zip can also be shared straight to Flashback.
- One line for Android: "Include media" unlocks the photos + stickers and voice tiles; the app still reads only the text.
- **If the export option is missing**: "Advanced chat privacy" («خصوصية الدردشة المتقدمة») is turned on for that chat, which hides export. Either person can turn it off in the chat's settings and then export. The exact path to that setting is [TO VERIFY].

### 6.8 Still not verified

From `docs/whatsapp-formats.md` section 6, all still [TO VERIFY]:

- iPhone English;
- iPhone with media (`<attached: …>`);
- 24-hour clocks;
- Arabic-Indic digits on iPhone;
- "deleted" as seen on Android by the other person;
- albums on Android;
- Hijri calendar;
- the message cap on very long chats.

Added by this plan: Android `AUD-` audio files, video calls, unsaved-contact (phone-number) senders, other iPhone system lines, and the English iPhone guide labels.

---

## 7. Instagram parser

The format was verified on the owner's own export (`docs/instagram-formats.md`, the source of truth). This section says what the code does with it (built in M4, `packages/flashback_core/lib/src/instagram/`).

### 7.1 Input

- One or more `.zip` parts of an "Export your information" download in JSON format, picked together. No manual unzip.
- Message files: `your_instagram_activity/messages/inbox/<thread folder>/message_<N>.json`, the older `messages/inbox/…`, and either of them inside one extra folder. Paths of a Facebook export are refused. `message_requests/`, `ai_conversations.json`, all media and every other folder are ignored.
- Each zip's central directory is read from the file tail (zip64 supported). Only message files are ever inflated.

### 7.2 Reading a thread

- `message_1.json` is the newest file, each file holds at most 10,000 messages, and inside a file messages are newest first. All files of a thread are joined, reversed, and sorted by `timestamp_ms` when they are not in order already. Messages of the same millisecond keep their order.
- **Mojibake fix**: Instagram writes each UTF-8 byte as its own `\u00XX` escape. Repair = take the code units as bytes and decode them as UTF-8; if a code unit is above 0xFF or the bytes are not valid UTF-8, keep the original. Applied to names, title, `content` and `share_text`.
- The time is turned into the device's local wall-clock time once (3.4). The system is asked for the time zone once per day of the chat: asking for every message took longer than the rest of the parse.
- What the sender typed is kept in memory (UTF-8, one block) for the custom word only, until the session ends.

### 7.3 Kind classification

There is no `type` field: the keys decide, in this order.

| Signal | Kind |
|---|---|
| `call_duration`, or a call line | call (not counted) |
| a reaction line ("Liked a message", "Reacted … to your message") | dropped |
| `audio_files` | voice |
| `photos` (also `.webp`) | photo |
| `videos` | video |
| `share.link`: host instagram.com or a part of it, first path segment `reel` / `reels` | reel |
| … first segment `p` | postShare |
| … first segment `stories` | storyShare |
| … host giphy.com or a part of it | gif |
| … anything else | linkShare |
| `share` without a link, or an attachment line alone | otherShare |
| `content` | text |
| nothing at all | blank (not counted) |

- Lines that Instagram itself writes are compared with exact templates (`ig_system_lines.dart`), after removing direction marks and outer spaces; `<NAME>` allows any name and `<EMOJI>` any symbol without letters. A new line is added to that list and nothing else changes. Each template says whether it was seen in the owner's export.
- Laughs, the question mark and the custom word look at what the sender typed: texts, captions, and a comment typed with a share. Never at `share_text` (somebody else wrote the post) and never at Instagram's own lines.
- Media typing is always "full". The stats engine and the turn classifier (8.2) are the same as for WhatsApp.

### 7.4 Edge cases

| Case | Handling |
|---|---|
| HTML export | No `message_N.json` but `message_N.html` → `htmlExport`, the "re-export as JSON" screen. |
| Split export | All parts are picked together; threads are joined by folder name. The same part picked twice is harmless. Two different exports together: each message once (same time, sender, kind and text). |
| Missing part | A thread whose numbers do not run from 1 without a gap, or whose folder holds only media, is listed as incomplete; opening it gives `missingPart`. A picked part without any message file gives `missingPart` at once. **Not detectable:** a missing file at the old end of a thread (1 and 2 picked, 3 missing), because nothing in the export says how many files there are. |
| Conversation list | Per thread only the first 16 KB (compressed) of one file are inflated, for `participants`. The owner is the one name that is in more threads than any other; the conversation is named after the other person. Only when that is not clear, and for groups, one whole file is inflated for its `title`, which stands after the messages. No message is parsed. Sorted by the total size of the thread's message files. |
| Group thread | More than two people in `participants` of the newest file (`message_1.json`), not counting "Meta AI" → listed as a group, refused with `groupChat`. How many different names write does not matter (decided 3 Dec 2026). |
| Meta AI called into a chat | It writes like a sender ("Meta AI"). It is never a person: not a participant, not the owner, and its messages are dropped before anything is counted, as if they were not in the file. |
| A sender who is not in `participants` | Dropped in the same way (decided 3 Dec 2026). |
| Deleted account | Appears as "Instagram User"; a participant like any other, the user can type a nickname. If it writes but is not in the list, it is the listed person who never writes. |
| `participants` names fewer than two people | The two who write are taken from the messages (more than two → `groupChat`, fewer → `oneSidedChat`). |
| Two threads with the same title | Two conversations: a thread is known by its folder. |
| Two participants with the same display name | Messages carry names only, so they cannot be told apart → `oneSidedChat`. |
| Not a zip, corrupt zip, encrypted zip | Friendly error; nothing crashes. |

### 7.5 Instagram guide screen

Steps (labels to re-check, Meta renames them often; one 2026 source says "Export your information" / "Create export") [TO VERIFY]:

1. Open Accounts Center → Your information and permissions → Download your information.
2. Choose "Some of your information" → **Messages** only. This keeps the zip small.
3. Format **JSON** (not HTML), media quality Low, date range All time.
4. Wait for Meta's email (can take from minutes to days), download the zip, come back and pick it.

Button target, **verify before release**:

- Primary: `https://accountscenter.instagram.com/info_and_permissions/dyi/` [TO VERIFY — the deep-link path is from memory and was not confirmed by search]
- Fallback if the deep link breaks: `https://accountscenter.instagram.com/` (entry point confirmed by public guides; the user then follows step 1).

The link opens in the external browser. The app itself never talks to Meta.

---

## 8. Stats — precise definitions

Common terms:

- **Countable message**: a row whose kind is not `system`, `call`, `deleted` or `blank`. Deleted messages and calls are excluded from every total (Q9). The rules verified in `docs/whatsapp-formats.md` section 5 also apply:
  - Empty-body WhatsApp lines (Android view-once photos and calls, which cannot be told apart, and the empty line that starts an iPhone album) are `blank` and excluded from all counts, including streaks, conversation starts and reply times.
  - iPhone call lines («مكالمة صوتية…», and "Voice call…" [TO VERIFY]) are `call` and excluded.
  - A caption counts as text for laughs and the custom word, and its message stays a media message (counted once, as media).
  - A live location counts as one `location` message; its empty continuation line is not a new message.
  - Classification uses exact tokens per locale, never a loose keyword search (6.4).
- **Period window** (Q4): anchored on the day of the **last message in the export**, not on today, so an older export still has a meaningful "last week". Last week = the 7 calendar days ending on the anchor day; last month = 30 days; last year = 365 days; whole chat = first to last message. The window start is clamped to the first message.
- **Period label**: «آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة» (English: Last week / Last month / Last year / Whole chat), never a calendar year such as "2026". If clamping makes the window equal to the whole chat, the label shows «كل المحادثة».
- **Day**: local calendar day, `dayIndex` from 3.4.
- All stats are computed over countable messages inside the window, except where stated.

| Stat | Definition |
|---|---|
| **Total messages + split** | Count of countable messages; per-sender counts; split bar = each sender's share. |
| **Reels (Instagram)** | Messages of kind `reel`, with per-sender split. Reels only; shared posts do not count (Q10). |
| **Photos + stickers (WhatsApp, typed card)** | Messages of kind `photo` plus kind `sticker`, with split. |
| **Media shared (WhatsApp, untyped card)** | All media messages (photo, sticker, video, gif, voice, audioFile, document, mediaUnknown), with split. The sheet adds the one-line note from 6.6. |
| **Longest streak** | Longest run of consecutive days with at least one countable message from either person (Q5). Reported as length, start date, end date. Ties → the most recent. Clipped to the window. |
| **Laughs** | Number of messages containing at least one laugh; a message counts once however many laughs it holds (Q7). With split. Detection in 8.1. |
| **Voice messages (typed card)** | Messages of kind `voice`, with split. On iOS WhatsApp this includes other audio files. |
| **Most active day (WhatsApp, untyped card)** | The day in the window with the most countable messages; ties → the most recent day. The tile shows the date; the sheet shows that day's total and per-person split. |
| **Who starts conversations** | Number of *starts* per person inside the window, as the turn classifier (8.2) decides. Tile shows who starts more and their share. |
| **Days with no messages** | Days inside the window with zero countable messages. The window's last day is the anchor day, so it always has a message. Only in "whole chat" is the first day guaranteed to have a message too. In last week / month / year the window's first day, and any run of days after it, can be silent, and those days count. Tile shows the count; the sheet lists dates grouped into ranges ("3–9 March, 7 days"). |
| **Custom word** | Occurrences of the user's word or phrase per sender (8.3). |
| **Fastest replier: share of replies within an hour** (WhatsApp and Instagram, both card variants) | Replies and their waits come from the turn classifier (8.2).<br>• Score per person: the share of their replies with a wait of 60 minutes or less.<br>• Fewer than 10 replies by either person → unavailable; the strip is **hidden entirely**, with no placeholder text.<br>• The higher share wins. When the two exact shares differ by less than 2 percentage points (exactly 2 is not close), fewer waits of more than 24 hours wins; if those are equal too, it is a **tie**. A winner by waits can have the slightly lower share, so the sheet then says how it was decided.<br>• Shown as a whole percentage, rounded to nearest; but 100% only when every reply is within the hour, and 0% only when none is.<br>• Strip: «الأسرع ردًا», the winner's name and «97% خلال ساعة» / "97% within an hour". On a tie, «تعادل» and the share over both people's replies together, which always lies between their two shares.<br>• Sheet, per person: a bar as long as their share; the usual reply time while chatting (median of the waits under 6 hours; under a minute reads «أقل من دقيقة», then whole minutes rounded up, then hours; left out when every wait was longer); and their longest wait, with a line that **names the person who replied late** («أطول انتظار قبل رد علي: 3 أيام، بدأ في 12 مارس») and the day the wait began (minutes, hours below 48, then days, rounded to nearest; of equal waits the most recent). Then one note on how it is measured.<br>• Precision: WhatsApp Android timestamps have minutes only, so a reply in the same minute is a wait of 0. No rule depends on it. |

Each stat also carries `available: true/false`; the card variant (6.6) decides which stats are shown.

### 8.1 Laugh detection

Decided (Q7): a message counts once if it contains at least one laugh. Laughs are looked for in `text` messages and in media captions (6.4), never in placeholders, file names or system lines.

Normalisation for laugh detection: lower-case Latin; remove tatweel `ـ`, Arabic diacritics and zero-width characters; map the Heh variants ھ (U+06BE) and ە (U+06D5) to ه. The word-matching folds from 8.3 (such as ة → ه) are **not** applied here.

| Family | Rule (after normalisation) | Matches | Does not match |
|---|---|---|---|
| Arabic ه | 3 or more consecutive ه anywhere | ههه, ههههههه, هـهـهـ (tatweel removed) | هه |
| Arabic ها | ها repeated 2+ times, optional trailing ه | هاها, هاهاها, هاهاه | ها |
| Arabic خ | 3 or more consecutive خ | خخخ, خخخخخ | خخ |
| lol | whole token `l+o+l+` | lol, lool, lolll | lollipop |
| lmao / lmfao | whole token `l+m+a+o+` / `l+m+f+a+o+` | lmao, lmaooo, lmfao | — |
| haha / hehe | whole token `(h+a+){2,}h*` / `(h+e+){2,}h*` | haha, hahaha, hahah, hehe, heheh | ha, hah, he |
| Emoji | any of 😂 🤣 😆 😹 💀 😭 (😭 added 2 Dec 2026: every 😭 counts, even a single one) | — | — |

"Whole token" means bounded by the start or end of the text or by a non-letter character, using Unicode-aware letter classes, so Latin laughs glued to Arabic letters are not mistaken for words.

### 8.2 The turn classifier (decided 3 Dec 2026, replaces all earlier rules)

One classifier decides both who starts and who replies. It goes through the **whole history**, over countable messages only (system, call, deleted and blank lines, and Instagram reaction lines, which are read as `system`, are skipped). A result counts when its message is inside the period window. Code: `turn_classifier.dart`.

A *run* is a series of messages by the same person. Each run has a **reference time** (its first message) and an **awaiting** flag. A run is awaiting if it started a conversation, or as soon as **any** of its messages asks a question; it stays awaiting until the other person replies. For each message m from S, with gap = m's time − the previous message's time:

| | Case | Result |
|---|---|---|
| a | No previous message, or gap > 14 days | START by S. New run, awaiting, reference = m. |
| b | The other person O wrote last, gap < 6 h | REPLY by S, wait = m − O's reference. New run, not awaiting. |
| b | O wrote last, gap ≥ 6 h, and O's run is awaiting | REPLY by S (late), wait = m − O's reference. New run, not awaiting. |
| b | O wrote last, gap ≥ 6 h otherwise | START by S: the conversation had ended naturally. New run, awaiting, reference = m. |
| c | S wrote last, gap ≥ 6 h, the run is not awaiting | START by S: re-opening after a natural end. Awaiting, reference = m. |
| c | S wrote last, otherwise | Continuation. The run keeps its reference: follow-ups never reset the wait. |

The table gives the state right after m; if m itself asks a question, its run is awaiting in every row. A message asks when its text or caption contains "?" or "؟" **after links are removed** (`question_detector.dart`: addresses with a scheme, with `www.`, or a bare domain with a path or query; a question mark right after a link belongs to the sentence). The answer is stored as a flag per message; the text is not kept. The Instagram parser (M4) must set the same flag.

The owner's eleven cases, all in `turn_classifier_test.dart`:

1. A "hi" Monday 10:00, no answer; B Wednesday 20:00 → REPLY by B, wait 58 h. Starts: A 1, B 0.
2. A Monday 10:00, A Wednesday 20:00 "??", B Wednesday 20:02 → one REPLY by B, wait from Monday 10:00. Starts: A 1.
3. Active chat; A "good night" 23:00; B 09:00 the next day → START by B, not a reply.
4. The same, but A's last message is "where are you?" / «وينك؟» → REPLY by B, wait 10 h.
5. A fast chat of five quick bursts each way → every reply within an hour.
6. Gap over 14 days → START, no reply.
7. A "bye" 23:00 (active chat), A "hi" 09:00, B 09:05 → START by A at 09:00, REPLY by B, wait 5 minutes.
8. Window edge: a reply whose opening message is before the window counts with its whole wait; the first message inside is judged from the history.
9. The longest-wait line names the person who replied late.
10. Active chat; A «وينك؟» 23:00, A «صباح الخير» 09:00, B 09:05 → one REPLY by B, wait from 23:00; no START by A at 09:00.
11. Active chat; A's last message at 23:00 is the link `https://youtube.com/watch?v=x`; B 09:00 → START by B.

Why 6 hours (Q6): shorter than a night's sleep, so the next morning can be a new start; longer than the usual pauses of a day (a class, part of a work shift, a film, a nap), so those do not start a new conversation. Both limits are one constant each.

### 8.3 Custom word matching (decided, Q8)

Input: a word or a short phrase (proposed limit: 3 words, 30 characters).

Normalisation, applied identically to the user's input and to message text:

1. Lower-case Latin letters.
2. Remove tatweel, Arabic diacritics and zero-width characters.
3. Fold letters: أ إ آ ٱ → ا; ى → ي; ئ → ي; ؤ → و; ة → ه.
4. Drop standalone ء (U+0621).
5. Collapse any letter repeated 3 or more times to a single letter (حبيييبي → حبيبي).

Tokens are split on any character that is not a letter or digit (Unicode-aware).

Matching:

- Single word W: a token T matches if T = W, or T = P + W where P is one or two letters, each from و ف ب ك ل. So وحبيبي, فحبيبي, بحبيبي, لحبيبي, وبحبيبي all match حبيبي. Prefixes apply only to Arabic words.
- Phrase W1 W2 …: matches consecutive tokens; only the first token may carry a prefix.
- Count every occurrence; two in one message count as 2. `text` messages and media captions are searched; placeholders, file names (including iPhone document names) and system lines are not.
- Accepted consequences: «ال» is not a prefix, so الحب does not match حب. Rarely, a real word starting with those letters matches by accident (حر matches بحر).

### 8.4 Arabic sentences

- The card uses digits. Sentences (bottom sheets, setup hints) spell out numbers up to 100 in Arabic words; above 100 they use digits.
- `arabic_numbers.dart` implements counted-noun agreement: 1 ("رسالة واحدة"), 2 (dual, "رسالتان/رسالتين"), 3–10 (plural with reversed gender, "ثلاث رسائل"), 11–99 (singular, "إحدى عشرة رسالة", "خمس وعشرين رسالة"), 100 ("مئة رسالة").
- Templates are written so the number phrase always sits in the same grammatical case, which keeps a single form table.
- Verbs and pronouns follow the he/she choice per side ("أرسل / أرسلت", "ضحك / ضحكت", "بدأ / بدأت").
- Names are wrapped in Unicode isolates so Latin names inside Arabic sentences do not scramble the order.
- Register (Q11): light Modern Standard Arabic close to everyday speech, for example «سارة هي اللي تبدأ الكلام أكثر». You review all Arabic copy before release.
- The card uses Western digits 0–9 in both languages.

---

## 9. Performance

### 9.1 Budgets (to be measured, not promises)

| Scenario | Budget |
|---|---|
| 100k-message WhatsApp chat (about 6–10 MB of text), mid-range Android | Analysis ≤ 2 s; no dropped frames in the progress animation. |
| Same file, iPhone Safari | Analysis ≤ 5 s; no main-thread task longer than 50 ms caused by us. |
| 1M messages | Completes; peak memory ≤ 150 MB on web. |
| Multi-GB Instagram zip | Conversation list starts appearing within 3 s; memory use independent of zip size. |
| 80k-message Instagram thread (8 files) | No budget set. Measured in M4 on the development PC: about 2 to 3 s on the VM, half of it JSON decoding. |

### 9.2 Why the UI will not freeze on Flutter web

The problem: Flutter web has no real background isolates. `Isolate.spawn` is unavailable, and `compute()` on web simply runs the function on the main thread. Parsing 100k messages synchronously would freeze the tab for seconds, and iOS Safari may kill a tab that freezes or uses too much memory.

The solution:

1. **A real Web Worker running the same Dart code.** The worker is its own small package, `packages/flashback_worker` (built in M3; the plan first had `app/worker/worker.dart`): `web/worker.dart` imports `flashback_core` and `package:web` only and is compiled with `dart compile js` to `build/web/flashback_worker.js` by `tool/build_web.dart`, after `flutter build web`. Its `BlobByteSource` reads the picked `File` with `slice().arrayBuffer()`, and its message handling is tested in Chrome (`dart test -p chrome`). This is possible precisely because the core is pure Dart.
   - The main thread posts the picked `File` objects to the worker. Browsers pass `File` by reference, so no bytes are copied and the UI thread never holds the chat.
   - The worker reads slices (1–4 MB) with `file.slice().arrayBuffer()`, decodes UTF-8 incrementally, parses, fills the `MessageTable`, and computes stats.
   - The parser is a plain loop. About every 100 ms (checked with a `Stopwatch` inside the loop) it posts a progress message, and at the end one small JSON result. The loop never needs to yield, because the worker has its own thread. Posted messages are queued to the main thread, which stays free to animate the progress screen.
   - Cancel while a step runs = `worker.terminate()`. Leaving a chat otherwise keeps the worker for the next chat, after a `reset` (section 3.5).
   - Screens of the flow have no route names (they are tagged with route arguments): on the web, Flutter writes route names into the browser history, and each change makes the browser ask for the site's icon again.
2. **No main-thread fallback.** If the worker cannot start, we never parse on the main thread. At app start, before any file is picked, the app creates the worker and waits for a `ready` message. If `new Worker()` throws, the worker reports an error, or no `ready` arrives within 5 seconds, the app shows a friendly screen (`features/unsupported_browser/`): "Open this page in Safari or Chrome", with a "copy link" button. This mainly affects in-app browsers.
3. **Never touching what we do not need.** Zip handling reads the central directory and only the wanted entries by random access. Message text is dropped after each pass. Columns are typed arrays.

Remaining main-thread work on web is small and bounded: PNG encoding of the card (done once, right after the intro animation, before the user can tap Share) and normal rendering. Parsing and JSON decoding never run on the main thread.

### 9.3 Android

- Analysis runs in a Dart isolate. The isolate receives a file **path**, not bytes, and reads the file itself in chunks; only the small result crosses back.
- **Spike (M6, half a day; until then M4 ships plan B)**: how to read a multi-GB Instagram zip picked through the system picker without copying it into the cache. Plan A: a small Kotlin channel that opens the content URI as a file descriptor and serves `read(offset, length)` to our `ByteSource`. Plan B: accept the picker's cache copy, with a progress bar, a free-space check, and deletion right after. The guide's "Messages only, low quality" advice keeps most zips small either way.

### 9.4 Web delivery

- CanvasKit and all fonts are self-hosted (no CDN): `flutter build web --no-web-resources-cdn` (verified with Flutter 3.50.1; it also bundles the Roboto font the engine loads at start).
- Flutter web normally fetches fallback fonts (for example emoji) from `https://fonts.gstatic.com/s/` when it meets a glyph Rubik lacks, and chat names can contain emoji. As built (M3): `app/web/flutter_bootstrap.js` sets `fontFallbackBaseUrl` to our own `fonts/fallback/`, which holds the engine's exact files for Noto Color Emoji (all 10 slices, about 2 MB), Noto Sans Symbols, Symbols 2, Math and Arabic, copied by `tool/fetch_fallback_fonts.dart`. `tool/build_web.dart` lists them in the built `FontManifest.json` (website only, not the Android app), so the engine downloads and registers them all in one batch before it draws the first screen; the app's text style names them as fallback families. Every font the card can need is therefore in place before the pick, and nothing at all is requested after it (about 3 MB, once per visit). An HTML splash shows meanwhile.
- Arabic-script letters (checked 3 Dec 2026 by reading the fonts' own character tables): Rubik has the Arabic and Persian letters and both sets of Arabic digits, but not the Kurdish letters ە ڕ ڵ ێ ۆ ھ. Noto Sans Arabic (66 KB) covers them. `e2e/tests/fonts.spec.js` checks the tables of the built fonts and that the app's own text engine reports no missing character for «گچپ ژڤ ڕڵێۆ». Arabic letters join only inside one font, so on the website a user's own text (names, nicknames, the custom word) with such a letter is drawn wholly in Noto Sans Arabic (`user_text.dart`; the list of letters is generated from the fonts). Those texts look a little lighter than Rubik Black, because that font file has one weight.
- Other scripts (for example Chinese names) are not hosted: the engine asks our own site, gets a 404 and draws boxes. The CSP in section 10 blocks any other origin regardless.
- No service worker: our bootstrap does not register Flutter's (deprecated) one, and the build script deletes it.
- Installable to the home screen: complete web manifest (Arabic; English for a visitor who switched the site to English), 192/512 and maskable icons, `apple-touch-icon`; checked with Chrome's own installability check in the end-to-end tests.
- Initial load size on mobile data matters; measured at M3, with a simple HTML splash while the engine loads.

---

## 10. Privacy guarantees and how we prove them

| Guarantee | Mechanism | Proof |
|---|---|---|
| Android app cannot use the network | The release manifest contains **no `INTERNET` permission**, plus an explicit `tools:node="remove"` entry so no plugin can add it. Without that permission the OS refuses all sockets. | CI step inspects the release APK's permission list and fails unless it equals an explicit allow-list (expected: empty). Anyone can check the same thing on the Play listing ("no permissions"). |
| Website sends nothing anywhere | All assets same-origin, including CanvasKit and the emoji fonts (9.4). `app/web/_headers` (built in M3) sets a strict Content-Security-Policy: `default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self'; connect-src 'self'; worker-src 'self'; frame-ancestors 'none'; form-action 'none'; object-src 'none'; …`, plus `Referrer-Policy: no-referrer` and a `Permissions-Policy` that switches off camera, microphone and location. `'wasm-unsafe-eval'` is for CanvasKit; `'unsafe-inline'` for styles only, because the engine injects style elements whose content differs by browser. The browser itself blocks any request to another host. | `e2e/tests/privacy.spec.js` (Playwright, in CI) on the built site served with the same headers: the full flow with an emoji-heavy synthetic chat that carries a canary word asserts every request of the session is same-origin, **zero requests after the file is picked** (bottom sheets and sharing included), no WebSocket, no CSP violation, no failed request, nothing stored (local/session storage, cookies, IndexedDB, Cache Storage, service workers), and the emoji fonts were loaded from the site before the pick. A second run switches the browser **offline** after the page loaded and completes the flow. A third checks the headers on every response. `e2e/tests/instagram.spec.js` (M4) proves the same for Instagram with an invented two-part export, and that of a 600 MB part only about 25 KB are read. |
| No tracking code ships | No analytics, crash-reporting, ad, HTTP-client or font-download packages. | `tool/check_privacy.dart` in CI: fails if `pubspec.lock` contains a denied package (http, dio, firebase*, sentry*, google_fonts, *analytics*, …) or if source contains network APIs (`HttpClient`, `Socket`, `fetch(`, `XMLHttpRequest`, `WebSocket`, `sendBeacon`). Core additionally forbids `dart:io` and web imports. |
| Chat content is never stored | In-memory only. Picker cache copies are deleted in `finally` and at startup. No logging of message text; errors carry masked shapes only. `android:allowBackup="false"`. On web, nothing but the language preference goes to local storage, and only when the visitor switches. | Unit test on the error/diagnostic types; integration test asserts the cache directory is empty after a run. |
| The shared image contains only what the user sees | The export captures the card's own `RepaintBoundary`. | Golden test of the exported PNG (size 1080×1920, no buttons, no hint text). |
| No real chats in the repository | `.gitignore` excludes `*.zip`, `_chat.txt`, `WhatsApp Chat*`, every `*.json` and every `*.txt` except under `test/fixtures/` (Arabic exports have Arabic file names) and the two invented sample chats of 3.7 (`app/assets/demo/`, with a README marked SYNTHETIC). Every fixture file is under 20 KB, and its folder has a `MANIFEST.md` containing the word SYNTHETIC that explains where the files come from. Verified fixtures are byte-exact and protected by `.gitattributes` (`-text`). | `tool/check_fixtures.dart` in CI; `app/test/demo_samples_test.dart` proves the two samples are what the generator writes. |

User-facing: a short privacy screen ("your chat never leaves this device — try it in airplane mode"), and a Play "Data safety" declaration of no data collected or shared.

Honest limits: the static host necessarily sees the visitor's IP address when the site loads, like any website. No chat data is involved. The host is Cloudflare Pages; its Web Analytics and any other injected scripts stay switched off, and the CSP plus the Playwright request test would catch them if they were turned on.

The code is published in a public GitHub repository (Q20), so anyone can check these claims.

---

## 11. Testing strategy

| Layer | What | How |
|---|---|---|
| Core unit tests | WhatsApp header parsing, date-order resolution, continuation lines, body classification, system lines, group detection; Instagram mojibake, kinds, thread merge, split zips, HTML detection; zip index incl. zip64 records; text normalisation (each fold in 8.3), laughs (every row of the 8.1 table, positive and negative), custom word including one- and two-letter prefixes and phrases; every stat; rejection of groups, one-sided chats and non-Gregorian exports. | `dart test`, run on the VM **and** on Chrome (`-p chrome`) to catch JS number and RegExp differences. |
| Fixture matrix | WhatsApp, verified: the five byte-exact fixtures (Android ar/en × with/without media, iPhone ar without media). Each has a golden expected output, and a cross-check asserts that all five parse to the same message sequence except where the format loses information: Android without media → mediaUnknown and lost captions; Android GIF → video; iPhone view-once → photo; Android calls/view-once → blank. Dedicated tests cover the sticker trap (`تم حذف الملصقات` is a sticker, never deleted), names with emoji and leading combining marks, empty continuation lines, and iPhone document file names not counted as captions. Unverified variants (iPhone English, 24-hour, with-media iPhone) use small invented fixtures with their own MANIFEST.md, marked as such. Instagram: tiny JSON threads; zips are built inside the test with `archive`. | Golden comparisons. |
| Round-trip / fuzz | Generate random synthetic chats → serialise in a random supported format → parse → must equal the original. Random garbage lines must never throw. | Seeded generator in `test/generators/`. |
| Stat edge cases | Midnight boundaries, exactly 6 hours, streak ties, window clamping, empty window, one-sided days, silent first days in rolling windows, most-active-day ties, card variant at 89 / 90 / 91 % typed media and with zero media. Turn classifier: the owner's eleven cases (8.2), every row of its table at the exact limits (6 hours, 14 days), questions with and without links, minute-precision data. Fastest replier: 60 minutes vs one second more; ties below and exactly at 2 points, judged on exact shares; waits over and exactly at 24 hours; 9 vs 10 replies per person; a chat like the owner's. | Hand-built timelines with known answers. |
| Arabic phrases | 0, 1, 2, 3, 10, 11, 12, 20, 21, 99, 100, 101 × noun gender × he/she. | Table-driven tests reviewed by a native speaker (you). |
| Widget + golden | Each screen in ar/RTL and en/LTR; the card in every variant (Instagram, WhatsApp typed, WhatsApp untyped if Q1 needs it), long names, zeros, large numbers; bottom sheets. | `flutter_test` goldens with the bundled font. |
| Animation | Total duration about 2.5 s, final values exact, skipped on re-open and with reduced motion. | Widget test with a fake clock. |
| Integration, Android | Full flow with a synthetic file through a fake picker; share intent fired with one PNG. | `integration_test` on an emulator. |
| Integration, web | Full flow in Chromium and WebKit; privacy assertions from section 10; worker path, plus the "open in Safari or Chrome" screen when the worker is blocked. | Playwright. |
| Performance | Synthetic 100k and 1M-message chats; synthetic large zip with dummy filler entries. Time and longest-main-thread-task checks. | Scripted on CI (loose thresholds) and by hand on real devices. |
| Manual device pass | Real Android phone and real iPhone Safari: picking, RTL, share to Instagram story, in-app-browser fallback. | Checklist before release. |

No test ever uses a real export. Format facts enter the suite only through the hand-run checklist in 6.6.

---

## 12. Result card and sharing (implementation notes)

- Layout, top to bottom:
  - period label («آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة») + source badge + "A و B" + logo (concept "memory bubble": lime chat-bubble outline with a pink counter-clockwise history arrow, on `#0D0B1A`; your final asset replaces a placeholder);
  - violet tile (total + split bar);
  - pink tile (Instagram: reels; WhatsApp typed: photos + stickers; WhatsApp untyped: media shared);
  - 3×2 grid of small tiles: streak, laughs, voice (most active day on the untyped WhatsApp card), who starts, no-message days, custom word;
  - full-width "fastest replier" strip, shown whenever the stat is available and **hidden entirely** when it is not (no placeholder text). The layout is a vertical stack with flexible spacing: without the strip, the tiles and gaps grow evenly to fill the 9:16 canvas, so the card stays balanced. Golden tests cover both versions. The strip shows: label «الأسرع ردًا», the winner's name (or «تعادل») and their share of replies within an hour in digits. Its sheet shows, per person, a bar of that share, the usual reply time while chatting and the longest wait with its date, plus a one-line note (definition in section 8);
  - footer «اصنع فلاش باك لمحادثتك» (English: "Make a Flashback for your chat").
- Every tile is a button opening a bottom sheet (on a desktop page it fills the pane beside the card, 3.6) with per-person numbers, or dates for streak and no-message days. Sheets use the sentence builders from 8.4.
- First open: one 2.5 s controller; tiles fade/slide in one after another and numbers count up from 0 with an ease-out. Later opens and reduced-motion users see the final state immediately.
- Share is enabled when the animation ends. The PNG is rendered then, so the tap can call the share API immediately (required by Safari).
- Sharing uses the system share sheet only (Q15): no Meta app ID, no direct story intent. Android: share sheet with the PNG. Web: `navigator.share` with the file; fallback is a download / long-press-to-save view.

---

## 13. Milestones

Target: **website (WhatsApp + Instagram) live before 31 Dec 2026.** The Android app follows whenever a Google Play developer account exists. It has no fixed date and never blocks the website. Android builds are still developed and tested on your phone throughout, as sideloaded builds.

Assumption: you are available as needed, and about 22 working days remain before 31 Dec. Dates are rough.

| # | Milestone | Rough duration | Target dates | Done when |
|---|---|---|---|---|
| M0 | Foundations: you run the 6.6 checklist on your Android phone and iPhone and report line shapes; create the public GitHub repo under Denver6-d; workspace skeleton; CI with privacy checks; synthetic fixture generator. Android package `io.github.denver6d.flashback`, Flutter's default icon until your assets arrive. | 2 days | 2–3 Dec | Empty app builds for Android and web; CI green; checklist results turned into synthetic fixtures. |
| M1 | WhatsApp core: sniffer, parser, classifier, rejection of groups / one-sided / non-Gregorian exports, message table, period windows, all stats including the card variant and most active day. | 5 days | 4–10 Dec | Fixture matrix and stat tests pass on VM and Chrome; 100k synthetic chat within budget on the VM. |
| M2 | App UI, developed on Android: flow, setup, isolate runner, result card (typed and untyped WhatsApp variants), sheets, intro animation, Arabic/English phrases, system share sheet. | 6 days | 11–17 Dec | Full WhatsApp flow on your Android phone with a synthetic file; you have reviewed the first batch of Arabic copy. |
| M3 | Web: worker build, worker handshake and "open in Safari or Chrome" screen, web picker, `.txt` and zip input, web share, self-hosted assets, CSP, staging deploy. | 3 days | 18–20 Dec | **WhatsApp complete** on Android and on iPhone Safari; Playwright privacy test green. |
| M4 | Instagram: zip index (zip64, multi-part), thread parser, mojibake, conversation list, guide screen with Meta link, reels tile, HTML-export error. Android reads big zips with plan B (9.3). | 5 days | 21–27 Dec | Full Instagram flow on both platforms with synthetic zips. |
| M5 | Website release: performance on real devices, manual device pass, final Arabic copy review, privacy screen, verify every [TO VERIFY] and the Meta URL, production deploy. | 3 days | 28–30 Dec | **Website live with both sources.** 31 Dec is buffer. |
| M6 | Android release, after the website, with no fixed date: Play developer account, upload with package `io.github.denver6d.flashback` (fixed forever after this), your final icon, signing, store listing, Data safety form ("no data collected"), APK permission check, big-zip spike (9.3), share-target if it was cut earlier. | ~3–4 days of work, plus Google's waiting time | When the account exists | App in production on Google Play. |

Note for M6, for later: Google currently requires personal developer accounts created after 13 Nov 2023 to run a closed test with at least 12 testers opted in for 14 continuous days before applying for production access. Organisation accounts are exempt but need a D-U-N-S number [TO VERIFY when the account is created]. Plan about three weeks of calendar time for this.

If the website date is at risk, cut in this order (none affects correctness):

1. Offline/PWA polish.
2. Android no-copy big-zip reader (keep plan B); moves to M6.
3. Android share-target intake (Q3); moves to M6.

Android-only items never block the website.

Top schedule risks:

- Unverified WhatsApp Arabic strings, mitigated by the M0 checklist.
- Safari-specific surprises, mitigated by testing on WebKit from the first day of M3.
- In-app browsers that block workers; their users get the "open in Safari or Chrome" screen.
- Final icon and logo assets come from you; the card and the app use placeholders until they arrive (needed by M5 at the latest).

---

## 14. DECISIONS (1 Dec 2026)

| Q | Decision | Where in the plan |
|---|---|---|
| Q1 | Option C, adaptive WhatsApp card. Typed card when ≥ 90 % of media messages in the window are typed; otherwise the untyped card: pink tile = "media shared" (all media kinds, including mediaUnknown) with a one-line note in its sheet, and the voice tile replaced by "most active day" (ties → most recent; sheet shows that day's total and split). | 6.6, 8, 12 |
| Q2 | Accept a `.txt` and a zip, on **both** platforms (verified: Android exports are zips too); read only the chat text entry. | 6.1 |
| Home order | The home screen lists Instagram first, then WhatsApp. | 2 |
| WhatsApp formats | Verified 1 Dec 2026 (`docs/whatsapp-formats.md`); its section 5 rules are adopted. The guide names «نقل الدردشة» / "Export chat" and explains "Advanced chat privacy". | 6, 8 |
| Q3 | Android share-target: yes. On the cut list, but not first. | 5, 6.1, 13 |
| Q4 | Anchor on the last message in the export; rolling 7 / 30 / 365 days. Card label «آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة», never a calendar year. | 2, 8, 12 |
| Q5 | A streak day counts if either person wrote. | 8 |
| Q6 | Conversation gap N = 6 hours, inside the turn classifier decided on 3 Dec 2026. | 8, 8.2 |
| Q7 | A message containing at least one laugh counts once. Arabic: 3+ consecutive ه, هاها-style, خخخ (3+); two-letter هه does not count. Latin: lol / lmao / lmfao with stretched letters, haha / hehe (2+ repeats). Emoji 😂🤣😆😹💀😭 (😭 added 2 Dec 2026). | 8.1 |
| Q8 | Whole-token match that also accepts a one- or two-letter prefix from و ف ب ك ل; full normalisation of both the word and the text; every occurrence counts; short phrases allowed. | 8.3 |
| Q9 | Deleted messages and calls are excluded from totals. | 8 |
| Q10 | Instagram pink tile: reels only. | 8 |
| Q11 | Light Modern Standard Arabic close to everyday speech (example «سارة هي اللي تبدأ الكلام أكثر»); Western digits 0–9 on the card; you review all Arabic copy. | 2, 8.4 |
| Q12 | Non-Gregorian exports rejected politely with instructions. | 6.5 |
| Q13 + Q17 | No Play developer account yet; a late Android release is fine. Website live before 31 Dec 2026; Android published whenever an account exists. | 13 (M6) |
| Q14 | One-sided chats rejected politely. | 6.5 |
| Q15 | System share sheet only. | 12 |
| Q16 | You are available as needed, have an Android phone and an iPhone, and run the 6.6 checklist yourself. | 6.6, 13 (M0) |
| Q18 | Android 7 / API 24 and iOS Safari 16.4+. | 2 |
| Q19 | "Flashback Chats" / "فلاش باك"; footer «اصنع فلاش باك لمحادثتك». | 2, 12 |
| Q20 | Public GitHub repository under Denver6-d, created at M0, not before. | 2, 10, 13 |
| Web fallback | No main-thread parsing. If the Web Worker cannot start, show a friendly "open in Safari or Chrome" screen. | 9.2 |
| Empty-day rule | In last week / month / year the window's first day can be silent; only "whole chat" guarantees messages on the first and last day. | 8 |
| Fastest replier | Decided stat: since 3 Dec 2026 the share of replies within an hour, from the turn classifier (definition in 8 and 8.2). When unavailable, the strip is **hidden entirely**, with no placeholder text on the shareable card. | 8, 12 |
| Hosting (closed) | Cloudflare Pages, starting on the free `*.pages.dev` subdomain; a custom domain maybe later. The CSP and other headers go in `web/_headers`. Cloudflare Web Analytics and any other host-injected analytics stay **off**; checked after each deploy by the Playwright request test (section 10). | 9.4, 10, 13 |
| Package name (closed) | `io.github.denver6d.flashback`. It cannot change after the first Play upload. | 13 |
| Logo / app icon (closed) | Concept "memory bubble": a lime `#C8F560` chat-bubble outline with a pink `#FF4F8B` counter-clockwise history arrow inside, on `#0D0B1A`. You will provide the final icon and logo assets; until then the app uses Flutter's default icon. | 12, 13 |

### Still open

Nothing at the moment.

---

## 15. References consulted (public pages, 1 Dec 2026)

- Google Play Console Help — testing requirements for new personal developer accounts: https://support.google.com/googleplay/android-developer/answer/14151465
- Instagram Help Center — downloading your information: https://help.instagram.com/181231772500920
- Meta — Accounts Center "Download your information" announcement: https://about.fb.com/news/2023/10/manage-your-information-across-apps/
- Flutter docs — web renderers: https://docs.flutter.dev/platform-integration/web/renderers
- `file_picker` documentation: https://pub.dev/packages/file_picker
- `isolate_manager` (background on web workers for Dart; not a planned dependency): https://pub.dev/packages/isolate_manager
- Third-party WhatsApp export notes (limits, zip contents; not authoritative): https://dev.to/chattopdf/whatsapp-chat-export-complete-guide-iphone-android-zip-pdf-2026-10lo , https://whatstk.readthedocs.io/en/latest/source/getting_started/export_chat.html
