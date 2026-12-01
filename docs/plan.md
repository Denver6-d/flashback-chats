# Flashback Chats (فلاش باك) — Plan

Status: plan only, written 1 Dec 2026; decisions recorded 1 Dec 2026 (section 14). No code exists yet.
Target: website (WhatsApp + Instagram) live before 31 Dec 2026. The Android app is published whenever a Google Play developer account exists, with no fixed date (section 13).

Conventions used in this document:

- **[TO VERIFY]** marks a fact taken from memory or third-party sources that must be confirmed before we rely on it.
- **Q1, Q2, …** point to the DECISIONS table in section 14 (the former open questions, now decided).
- Invisible characters are written as tokens: `⟦LRM⟧` = U+200E, `⟦RLM⟧` = U+200F, `⟦NNBSP⟧` = U+202F, `⟦LRE⟧` = U+202A, `⟦PDF⟧` = U+202C.
- Every chat example below is invented. Names like Sara / Omar / سارة / عمر are placeholders.

---

## 1. Hard rules

1. No real chat export is ever searched for, opened, read, printed or copied on the development machine, by a person or by a tool. Tests and examples use only small synthetic fixtures we invent.
2. No analytics, no crash reporting, no network call that carries chat data. The app makes no network calls at all after its own static files load (web) and has no network permission (Android).
3. Chat content lives in memory only, for the duration of one analysis. Nothing is written to disk except the exported card image the user explicitly asks for.
4. One-to-one chats only. Groups, one-sided chats (only one person ever wrote) and non-Gregorian exports are detected and politely rejected.

Because of rule 1, real-world format details are confirmed through a **verification checklist that you run by hand** (section 6.6): you look at a throwaway test chat on your own phones and report line *shapes*, never content.

---

## 2. Product summary (as decided)

| Area | Decision |
|---|---|
| Platforms | Flutter Android app, and the same Flutter code built as a website for iPhone users. No server. |
| Names | "Flashback Chats" (English) / "فلاش باك" (Arabic). |
| Sources | WhatsApp exported chat: a `.txt`, or the iOS `.zip` (only the chat text entry is read); on Android the export can also arrive directly from WhatsApp's share sheet. Instagram "Download your information" export (JSON). |
| Scope | One chat, two people. |
| Periods | Rolling 7 / 30 / 365 days ending on the last message in the export, or the whole chat; clamped to the chat's length. Card label «آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة», never a calendar year. |
| Setup | Names from the file or a nickname per side; he/she per side, always asked. |
| Result | One 9:16 summary card with tappable tiles, bottom sheets, a first-open count-up, and "Share to story" that exports only the card through the system share sheet. WhatsApp uses an adaptive card (section 6.6). Footer «اصنع فلاش باك لمحادثتك». |
| Languages | Arabic (RTL, default) and English. Playful tone; Arabic in light Modern Standard close to everyday speech. Western digits 0–9 on the card. |
| Identity | Background `#0D0B1A`, text `#F6F3FF`, muted `#A49FBF`, surface `#1A1730`, lime `#C8F560`, pink `#FF4F8B`, violet `#6C4BFF` / `#8B6CFF`, font Rubik. |
| Minimum versions | Android 7 (API 24); iOS Safari 16.4+. |
| Order | WhatsApp complete first, then Instagram, then publish both together on the website before 31 Dec 2026. Android app when a Play developer account exists. |
| Code | Public GitHub repository under Denver6-d, created at M0. |

User flow:

1. Home: pick source (WhatsApp / Instagram), language toggle. On Android the user can also arrive here directly from WhatsApp's share sheet, which skips steps 2–3.
2. Guide: how to export (WhatsApp steps; Instagram steps plus a button to Meta Accounts Center).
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
  call, deleted, system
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
4. `dispose` → frees everything; on web `worker.terminate()`.

Only small JSON crosses the boundary: names, counts, and date lists. Chat text never reaches the UI thread.

### 3.6 App layer

- State: plain `ChangeNotifier` controllers and the stock `Navigator`. The app is a linear flow of about eight screens, so no state-management or routing package.
- Strings: `flutter_localizations` + ARB files for UI labels. Generated sentences (gender and number agreement) live in hand-written Dart phrase builders, one per language (section 8).
- Card: a fixed 360×640 logical design canvas inside a `FittedBox`, wrapped in its own `RepaintBoundary`. Export captures that boundary at pixel ratio 3 → 1080×1920.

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
└─ tool/                             # build_web script, check_privacy.dart, check_fixtures.dart
```

---

## 5. Packages

Versions are not pinned here; at M0 we take the latest stable of each and commit `pubspec.lock`. Every package below must be re-checked at M0 for web support and for manifest side effects.

| Need | Choice | Why | Notes |
|---|---|---|---|
| File picking, Android | `file_picker` | Mature, multi-select, extension filter, uses the system picker so no storage permission. | It copies the picked file into the app cache [TO VERIFY for the version we pin]. Fine for WhatsApp files. For multi-GB Instagram zips this doubles storage and takes time: see the spike in 9.3. We delete the cache copy in a `finally` block and again at startup. |
| File picking, web | Our own ~40-line `<input type="file" multiple>` wrapper using `package:web` | We need the browser's real `File` objects: they can be posted to a Web Worker with zero copy and read with `slice()`. Picker packages hide the `File` or load all bytes into memory. | `accept=".zip,.txt"`. |
| Receiving a shared export, Android (decided, Q3; on the cut list) | Small Kotlin intent handler, or `receive_sharing_intent` | Lets the user do "WhatsApp → Export chat → Flashback" with no file manager step. | Only the `.txt` URI is ever opened. |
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

### 6.1 What the user hands us

| Platform | Without media | With media |
|---|---|---|
| Android | A single `.txt` (named like `WhatsApp Chat with <name>.txt`), sent through the share sheet. | The `.txt` plus each media file as separate share attachments [TO VERIFY whether current versions zip them]. |
| iOS | A `.zip` containing `_chat.txt`. | A `.zip` containing `_chat.txt` plus media files. |

Consequence: iPhone users on the website will almost always have a **zip**, not a bare `.txt`. Decided (Q2): we accept both a bare `.txt` and a zip containing the chat text (`_chat.txt`, or a single `.txt` entry). From a zip we read only that text entry; media entries are never inflated. On Android the app also receives the export directly from WhatsApp's share sheet (Q3) and opens only the `.txt` URI, even when media files are shared alongside it.

Export size limits reported by third-party guides: about 40,000 most recent messages without media and about 10,000 with media, truncated silently [TO VERIFY; no first-party page found]. If true, "whole chat" may not be the whole chat. We always show the real covered date range, and we warn when a chat starts abruptly at a suspiciously round message count.

### 6.2 Line shapes

Android, English (US), 12-hour. Newer versions put `⟦NNBSP⟧` before AM/PM:

```
1/5/24, 9:07 PM - Messages and calls are end-to-end encrypted. Tap to learn more.
1/5/24, 9:07 PM - Sara: hi lol
1/5/24, 9:08 PM - Omar: first line
second line of the same message
1/5/24, 9:09 PM - Sara: <Media omitted>
```

Android, English (UK), 24-hour:

```
05/01/2024, 21:07 - Sara: hi
```

Android, Arabic locale with Arabic-Indic digits [TO VERIFY exact marks and separators]:

```
٥⟦RLM⟧/١⟦RLM⟧/٢٠٢٤، ٩:٠٧ م - سارة: ههههه
٥⟦RLM⟧/١⟦RLM⟧/٢٠٢٤، ٩:٠٨ م - عمر: <تم استبعاد الوسائط>
```

iOS, 24-hour, with seconds and square brackets. Lines whose body is not typed text start with `⟦LRM⟧`:

```
[05/01/2024, 21:07:15] Sara: hi
⟦LRM⟧[05/01/2024, 21:08:02] Omar: ⟦LRM⟧<attached: 00000012-PHOTO-2024-01-05-21-08-02.jpg>
⟦LRM⟧[05/01/2024, 21:09:40] Sara: ⟦LRM⟧sticker omitted
```

iOS, English (US), 12-hour:

```
[1/5/24, 9:07:15 PM] Sara: hi
```

Unsaved contact (fake number), wrapped in direction marks:

```
1/5/24, 9:07 PM - ⟦LRE⟧+000 00 000 0000⟦PDF⟧: hello
```

### 6.3 Parsing algorithm

1. **Decode** as UTF-8 in chunks (64–256 KB), strip the BOM, split on `\n`, drop trailing `\r`.
2. **Normalise the header region only** (the part before the sender): remove `⟦LRM⟧ ⟦RLM⟧` and U+202A–U+202E, U+2066–U+2069, U+FEFF; turn `⟦NNBSP⟧` and U+00A0 into a space; map Arabic-Indic (U+0660–0669) and Persian (U+06F0–06F9) digits to ASCII; map `،` to `,`. Message bodies are left untouched.
3. **Sniff** the first ~200 header-looking lines to fix one format for the file: Android dash style or iOS bracket style, separators, 2- or 4-digit year, seconds present or not, 12/24-hour, and the AM/PM tokens (`AM PM am pm a.m. p.m. ص م`).
4. **Date order** (day/month ambiguity), in this order:
   1. A 4-digit first component means year-month-day.
   2. Any first component above 12 means day-first; any second component above 12 means month-first.
   3. Otherwise score each reading over the whole file: fewer backwards jumps wins, then the smaller total time span wins (the wrong reading makes consecutive days look like monthly jumps).
   4. If still tied, ask the user one question ("Is the first message on 5 January or 1 May?").
5. **Header match** with one tolerant pattern per style, then field validation (month 1–12, hour range, and so on):
   - Android: `date[,] time[ AM/PM] - rest`
   - iOS: `[date[,] time[:ss][ AM/PM]] rest`
   Patterns avoid look-behind so they run on older Safari.
6. **Sender split**: `rest` is split at the first `": "`. No `": "` means a system line (Android). Once both senders are known, a split that yields a known sender is preferred, which protects names containing `": "`.
7. **Continuation lines**: any line that fails the header match is appended to the previous message with `\n`.
8. **Fake headers inside messages** (someone pasted a chat log): a header candidate is demoted to a continuation line if its timestamp jumps backwards by more than a day relative to the previous message, or if its sender is unknown while two senders are already established and the "third" sender never appears with consistent timestamps.
9. **Classify the body** (6.4) and write one row into the `MessageTable`.

### 6.4 Body classification

Matched on the body with direction marks stripped, case-insensitive. Filename patterns are language-independent, which makes them the most reliable signal:

| Signal | Kind |
|---|---|
| `IMG-<8 digits>-WA<digits>.<ext>` (Android) / `<8 digits>-PHOTO-<date-time>.<ext>` (iOS) | photo |
| `STK-…webp` / `…-STICKER-…` | sticker |
| `PTT-…opus` (Android voice note) | voice |
| `AUD-…` (Android audio file) | audioFile |
| `…-AUDIO-…` (iOS: voice notes and audio files look alike [TO VERIFY]) | voice |
| `VID-…` / `…-VIDEO-…` | video |
| `…-GIF-…` (iOS); Android GIFs appear as `VID-…mp4` [TO VERIFY] | gif / video |
| `DOC-…`, any other `(file attached)` or `<attached: …>` | document |
| iOS typed placeholders: `image omitted`, `sticker omitted`, `audio omitted`, `video omitted`, `GIF omitted`, `document omitted`, `Contact card omitted` | the matching kind |
| Android `<Media omitted>` and localized equivalents | mediaUnknown |
| `location: https://maps.google.com/…` / `Location: …` | location |
| `….vcf (file attached)` | contact |
| "This message was deleted" / "You deleted this message" and localized equivalents | deleted |
| Missed/answered call lines | call |
| Trailing `<This message was edited>` | stripped; the message stays `text` |
| Android `null` body (reported for view-once media) [TO VERIFY] | mediaUnknown |
| Anything else | text |

All localized strings (English and Arabic) live in one table, `wa_locale_tokens.dart`, and every Arabic entry is [TO VERIFY] until confirmed through the checklist in 6.6.

System lines to drop. On Android they have no sender. On iOS they carry the contact's name as sender and an `⟦LRM⟧`-prefixed body [TO VERIFY]:

```
1/5/24, 9:07 PM - Messages and calls are end-to-end encrypted. Tap to learn more.
1/5/24, 9:30 PM - Your security code with Sara changed. Tap to learn more.
[05/01/2024, 21:07:15] Sara: ⟦LRM⟧Messages and calls are end-to-end encrypted. …
```

Rule for iOS: a body that starts with `⟦LRM⟧` and is not an attachment or an "omitted" placeholder is treated as system.

### 6.5 Other edge cases

| Case | Handling |
|---|---|
| Group chat | Three or more consistent senders, or group system lines (created group, added, left, changed the group name). Polite rejection screen. A group where only two people ever spoke and no group system line survived cannot be told apart; accepted. |
| Only one sender (other side never wrote, or "Message yourself") | Rejected politely: "this chat needs two people" (Q14). |
| Non-Gregorian calendar on the phone (Hijri years 14xx, Buddhist 25xx) | Detected by year range [TO VERIFY that WhatsApp exports follow the device calendar]. Rejected politely (Q12) with instructions: switch the phone's calendar to Gregorian, export again, and pick the new file. |
| Out-of-order timestamps (clock changes) | File order is kept; negative gaps are clamped to zero. |
| Empty file, non-WhatsApp `.txt` | Sniffer finds fewer than N valid headers → "this does not look like a WhatsApp export". |
| Windows line endings, BOM, trailing blank lines | Normalised in step 1. |
| Unknown lines | Counted, never shown. A developer-only diagnostic can print *masked shapes* (letters → `a`, digits → `9`) so a format problem can be reported without exposing content. |

### 6.6 KNOWN RISK — media types in WhatsApp exports (decided: option C)

What each platform writes, to the best of current knowledge:

| | Without media | With media |
|---|---|---|
| **Android, English** | One generic line for photos, stickers, videos, GIFs and voice notes: `<Media omitted>`. Documents probably too [TO VERIFY]. No type information at all. | `IMG-20240105-WA0007.jpg (file attached)`, `STK-20240105-WA0003.webp (file attached)`, `PTT-20240105-WA0011.opus (file attached)`, `AUD-…`, `VID-…`, `DOC-…`. A caption follows on the next line. Media no longer on the phone, or older than the attachment cap, still appear as `<Media omitted>`. |
| **Android, Arabic** | Expected `<تم استبعاد الوسائط>` [TO VERIFY exact wording]. | Same filenames; suffix expected `(الملف مرفق)` [TO VERIFY]. |
| **iOS, English** | Typed placeholders, each prefixed with `⟦LRM⟧`: `image omitted`, `sticker omitted`, `audio omitted`, `video omitted`, `GIF omitted`, `document omitted`. Type information survives. Voice notes and other audio share `audio omitted`. | `⟦LRM⟧<attached: 00000012-PHOTO-2024-01-05-21-08-02.jpg>`, and likewise `-STICKER-`, `-AUDIO-`, `-VIDEO-`, `-GIF-`. |
| **iOS, Arabic** | Typed placeholders in Arabic, exact wording unknown [TO VERIFY]. | The word "attached" is localized [TO VERIFY]; the filename tokens (`PHOTO`, `STICKER`, `AUDIO`, …) are expected to stay in English [TO VERIFY]. |

What this means:

- iPhone exports keep enough information for "voice messages" and "photos + stickers" even without media.
- Android exports without media do not. That is the default export most Android users will make, and Android is our native app.
- Android exports with media keep type information only for media that was actually attached, so old messages can still be untyped (`MediaTyping.partial`).

Options:

| | Option | For | Against |
|---|---|---|---|
| A | Ask Android users to export **with media**; we read only the `.txt` and never open a media file. | Exact voice and photo+sticker counts where media is attached. | Export is slow and large for long chats. Without a share-target (Q3) the user must first save dozens or thousands of files somewhere. Old media may still be untyped. Users may feel uneasy handing photos to the app even though we do not read them. Possible 10,000-message cap. |
| B | **Merge**: on WhatsApp the pink tile becomes "media shared" (everything together) and the voice tile is replaced by a stat that needs no media types (candidates: most active day, longest message, late-night messages, emoji count, links shared). | Works for every export. Simple guide ("Export chat → Without media"). | WhatsApp card differs from the decided design; no voice stat on WhatsApp. |
| C | **Adaptive**: the card follows what the file contains. Typed export (iOS, or Android with media) → the decided tiles. Untyped export → option B's tiles, plus an optional hint on how to re-export with media. | Best result each file allows. | Two card variants to design and test; two Android users can get different cards. |
| D | Keep the decided tiles and show "—" for stats the file cannot support. | Least work. | Looks broken on the most common Android export. |
| E | Guess types from context. | — | Not reliable; rejected. |

**Decision (Q1): option C, adaptive card.** It applies to WhatsApp only; Instagram always uses its own card.

- *Media messages* = countable messages in the window of kind photo, sticker, video, gif, voice, audioFile, document or mediaUnknown. Location and contact are not media.
- *Typed ratio* = (media messages − mediaUnknown) / media messages.
- Typed ratio ≥ 90 % → **typed card**, the decided design: pink tile = photos + stickers, small tile = voice messages. This happens with iOS exports and with Android exports made with media.
- Typed ratio < 90 % → **untyped card**:
  - The pink tile becomes **"media shared"**: all media messages, including mediaUnknown, with per-person split. Its sheet shows a one-line note that this export does not separate photos, stickers, videos and voice notes.
  - The voice tile is replaced by **"most active day"** (definition in section 8).
- No media messages in the window → typed card. Its zeros are truthful.
- The variant is decided per window (`card_variant.dart`), so changing the period can change the card. The parser still reports `MediaTyping` (full / partial / none) and every stat carries `available: true/false`.
- The WhatsApp guide recommends "Without media" for speed. One line tells Android users that "Include media" unlocks the photos and voice tiles; we still read only the text.

Verification checklist (you run it on your own Android phone and iPhone at M0; nothing is read on the development machine):

1. On an Android phone and an iPhone, create a throwaway chat (two test accounts, or with someone who agrees) containing exactly: one text, one multi-line text, one photo, one photo with caption, one sticker, one video, one GIF, one voice note, one document, one deleted message, one edited message, one view-once photo, one missed call.
2. Export it eight ways: {Android, iOS} × {English, Arabic phone language} × {with media, without media}. Also note what kind of file(s) each export produces.
3. For each line type, report its *shape* (the placeholder or filename pattern and any invisible characters), retyped with invented names. These become the synthetic fixtures.
4. Separately, note whether a long real chat of yours exports completely or stops at a message cap (just the first date and the message count; no content).

---

## 7. Instagram parser

### 7.1 Input

- One or more `.zip` parts from "Download your information" in JSON format, picked as-is (multi-select). No manual unzip.
- We read only entries whose path matches `…/messages/inbox/<thread folder>/message_<n>.json`. Newer exports nest this under `your_instagram_activity/`; some have an extra root folder. The match is on the path suffix. `message_requests/` and all media are ignored.
- Each zip's central directory is read from the file tail (zip64 supported). Only matching entries are inflated.

### 7.2 Thread JSON (synthetic)

```json
{
  "participants": [{"name": "Sara Example"}, {"name": "Omar Example"}],
  "messages": [
    {"sender_name": "Omar Example", "timestamp_ms": 1704478200000,
     "content": "Omar Example sent an attachment.",
     "share": {"link": "https://www.instagram.com/reel/SYNTH123/"}},
    {"sender_name": "Sara Example", "timestamp_ms": 1704478100000,
     "audio_files": [{"uri": "…/audio/audioclip-1.mp4"}]},
    {"sender_name": "Sara Example", "timestamp_ms": 1704478000000,
     "content": "Ù\u0087Ù\u0087Ù\u0087Ù\u0087"}
  ],
  "title": "Omar Example",
  "thread_path": "inbox/omarexample_1"
}
```

- Messages are newest-first inside a file, and `message_1.json` is the newest file. We collect all files of the thread and sort ascending by `timestamp_ms`.
- **Mojibake fix**: Instagram writes each UTF-8 byte as its own `\u00XX` escape, so the last message above decodes to garbage until repaired. Repair = take the string's code units as bytes and decode as UTF-8, giving `هههه`. Guards: only when every code unit is ≤ 0xFF, and only if the UTF-8 decode succeeds; otherwise keep the original (this also survives Meta fixing the bug one day). Applied to `title`, participant names, `sender_name`, `content`, and share text.

### 7.3 Kind classification

| Signal | Kind |
|---|---|
| `share.link` contains `instagram.com/reel/` or `/reels/` | reel |
| `share.link` contains `/p/` | postShare |
| other `share` (story, profile, link missing because the content was removed) | otherShare |
| `audio_files` non-empty | voice |
| `photos` non-empty | photo |
| `videos` non-empty | video |
| `sticker` present | sticker |
| `call_duration` present | call |
| Auto-generated pseudo-messages such as "Liked a message" or "Reacted … to your message" in older exports (localized) [TO VERIFY] | system |
| otherwise | text |

Laughs and the custom word are counted only in `text` messages, so auto-generated lines like "sent an attachment." never count.

### 7.4 Edge cases

| Case | Handling |
|---|---|
| HTML export | No `message_*.json` found but `message_*.html` exists → friendly "re-export as JSON" screen with a shortcut back to the guide. |
| Split export | User selects all parts; threads are merged by folder name and messages de-duplicated on (sender, timestamp, content). Gaps in the `message_<n>` numbering → "a part seems to be missing". A part with no messages at all → "select the other parts too". |
| Conversation list | Built from each thread's `message_1.json` (title + participants), shown progressively. Sorted by total compressed size of the thread's message files (a free proxy for message count, known from the zip directory). |
| Group thread | `participants.length > 2` → shown greyed out as "group — not supported". |
| Deleted account | Appears as "Instagram User"; allowed, the user can type a nickname. |
| Two participants with the same display name | Distinguished internally by index; the setup screen asks for nicknames. |
| Facebook Messenger export (same folder shape under `your_facebook_activity/`) | Detected and politely rejected. |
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

- **Countable message**: a row whose kind is not `system`, `call`, or `deleted`. Deleted messages and calls are excluded from every total (Q9).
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
| **Who starts conversations** | A message is a *conversation start* if the previous countable message (from anyone, even outside the window) is at least **6 hours** earlier (Q6, reasons in 8.2), or if it is the first message of the chat. Count starts per sender inside the window. Tile shows who starts more and their share. |
| **Days with no messages** | Days inside the window with zero countable messages. The window's last day is the anchor day, so it always has a message. Only in "whole chat" is the first day guaranteed to have a message too. In last week / month / year the window's first day, and any run of days after it, can be silent, and those days count. Tile shows the count; the sheet lists dates grouped into ranges ("3–9 March, 7 days"). |
| **Custom word** | Occurrences of the user's word or phrase per sender (8.3). |
| **Fastest replier** (WhatsApp and Instagram, both card variants) | Uses only timestamps and senders, over countable messages. A *reply* is the first message from person B after a run of one or more messages from person A. Reply time = B's message time − the time of A's **last** message in that run. Rules:<br>• Replies with a gap ≥ 6 hours (the conversation-start N) are ignored; they start new conversations.<br>• A reply counts if B's message is inside the window; A's message may fall just before the window start.<br>• Per person, compute the **median** reply time: sort all durations in seconds, take the middle value, or the mean of the two middle values for an even count. Zero-length replies are real values and are kept, never dropped.<br>• Precision: WhatsApp Android timestamps have minute precision only, so a reply in the same minute measures 0 and many medians can be 0. iOS WhatsApp has seconds; Instagram has milliseconds.<br>• Faster median wins. **Tie** if the medians differ by less than 1 minute, or by less than 10 % of the slower median; the card then shows "tie" instead of a winner. Two zero medians are therefore a tie.<br>• If either person has fewer than 10 replies in the window, the stat is unavailable for that window. The strip is then **hidden entirely**; the shareable card shows no placeholder text.<br>• Display "usually within X": under 1 hour → whole minutes rounded up (minimum 1, so a 0 median reads "within 1 minute"); otherwise hours rounded to the nearest whole hour. |

Each stat also carries `available: true/false`; the card variant (6.6) decides which stats are shown.

### 8.1 Laugh detection

Decided (Q7): a message counts once if it contains at least one laugh. Laughs are looked for only in `text` messages.

Normalisation for laugh detection: lower-case Latin; remove tatweel `ـ`, Arabic diacritics and zero-width characters; map the Heh variants ھ (U+06BE) and ە (U+06D5) to ه. The word-matching folds from 8.3 (such as ة → ه) are **not** applied here.

| Family | Rule (after normalisation) | Matches | Does not match |
|---|---|---|---|
| Arabic ه | 3 or more consecutive ه anywhere | ههه, ههههههه, هـهـهـ (tatweel removed) | هه |
| Arabic ها | ها repeated 2+ times, optional trailing ه | هاها, هاهاها, هاهاه | ها |
| Arabic خ | 3 or more consecutive خ | خخخ, خخخخخ | خخ |
| lol | whole token `l+o+l+` | lol, lool, lolll | lollipop |
| lmao / lmfao | whole token `l+m+a+o+` / `l+m+f+a+o+` | lmao, lmaooo, lmfao | — |
| haha / hehe | whole token `(h+a+){2,}h*` / `(h+e+){2,}h*` | haha, hahaha, hahah, hehe, heheh | ha, hah, he |
| Emoji | any of 😂 🤣 😆 😹 💀 | — | — |

"Whole token" means bounded by the start or end of the text or by a non-letter character, using Unicode-aware letter classes, so Latin laughs glued to Arabic letters are not mistaken for words.

### 8.2 Why N = 6 hours (decided, Q6)

- It is shorter than a normal night's sleep, so the first message of a new day counts as a start. That matches the intuitive meaning: "who says good morning first".
- It is longer than the usual daytime pauses (a class, a work shift segment, a film, a meal, a nap), so a slow reply in the middle of the day is not mistaken for a new conversation.
- Lower values (2–4 h) reward the person who merely answers late; higher values (12–24 h) reduce the stat to "who texts first each day" and miss evening restarts.
- N is one constant. We will check it against synthetic timelines and your own impression during M2, and can change it without touching anything else.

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
- Count every occurrence; two in one message count as 2. Only `text` messages are searched.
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

### 9.2 Why the UI will not freeze on Flutter web

The problem: Flutter web has no real background isolates. `Isolate.spawn` is unavailable, and `compute()` on web simply runs the function on the main thread. Parsing 100k messages synchronously would freeze the tab for seconds, and iOS Safari may kill a tab that freezes or uses too much memory.

The solution:

1. **A real Web Worker running the same Dart code.** `app/worker/worker.dart` imports only `flashback_core` and is compiled with `dart compile js` to `web/flashback_worker.js` by the build script, before `flutter build web`. This is possible precisely because the core is pure Dart.
   - The main thread posts the picked `File` objects to the worker. Browsers pass `File` by reference, so no bytes are copied and the UI thread never holds the chat.
   - The worker reads slices (1–4 MB) with `file.slice().arrayBuffer()`, decodes UTF-8 incrementally, parses, fills the `MessageTable`, and computes stats.
   - The parser is a plain loop. About every 100 ms (checked with a `Stopwatch` inside the loop) it posts a progress message, and at the end one small JSON result. The loop never needs to yield, because the worker has its own thread. Posted messages are queued to the main thread, which stays free to animate the progress screen.
   - Cancel = `worker.terminate()`.
2. **No main-thread fallback.** If the worker cannot start, we never parse on the main thread. At app start, before any file is picked, the app creates the worker and waits for a `ready` message. If `new Worker()` throws, the worker reports an error, or no `ready` arrives within 5 seconds, the app shows a friendly screen (`features/unsupported_browser/`): "Open this page in Safari or Chrome", with a "copy link" button. This mainly affects in-app browsers.
3. **Never touching what we do not need.** Zip handling reads the central directory and only the wanted entries by random access. Message text is dropped after each pass. Columns are typed arrays.

Remaining main-thread work on web is small and bounded: PNG encoding of the card (done once, right after the intro animation, before the user can tap Share) and normal rendering. Parsing and JSON decoding never run on the main thread.

### 9.3 Android

- Analysis runs in a Dart isolate. The isolate receives a file **path**, not bytes, and reads the file itself in chunks; only the small result crosses back.
- **Spike (M6, half a day; until then M4 ships plan B)**: how to read a multi-GB Instagram zip picked through the system picker without copying it into the cache. Plan A: a small Kotlin channel that opens the content URI as a file descriptor and serves `read(offset, length)` to our `ByteSource`. Plan B: accept the picker's cache copy, with a progress bar, a free-space check, and deletion right after. The guide's "Messages only, low quality" advice keeps most zips small either way.

### 9.4 Web delivery

- CanvasKit and all fonts are self-hosted (no CDN) [TO VERIFY the current build flag for this, expected `--no-web-resources-cdn`].
- Flutter web normally fetches fallback fonts (for example emoji) from a Google CDN when it meets a glyph Rubik lacks, and chat names can contain emoji. We will self-host the needed fallback fonts and point the engine at our own origin, or disable the fetch [TO VERIFY the configuration option; expected `fontFallbackBaseUrl`]. The CSP in section 10 blocks the request regardless.
- Initial load size on mobile data matters; measured at M3, with a simple HTML splash while the engine loads.

---

## 10. Privacy guarantees and how we prove them

| Guarantee | Mechanism | Proof |
|---|---|---|
| Android app cannot use the network | The release manifest contains **no `INTERNET` permission**, plus an explicit `tools:node="remove"` entry so no plugin can add it. Without that permission the OS refuses all sockets. | CI step inspects the release APK's permission list and fails unless it equals an explicit allow-list (expected: empty). Anyone can check the same thing on the Play listing ("no permissions"). |
| Website sends nothing anywhere | All assets same-origin. A strict Content-Security-Policy (`default-src 'self'; connect-src 'self'; worker-src 'self'; form-action 'none'; …` exact directives [TO VERIFY] against Flutter web's needs) makes the browser itself block any request to another host. | Playwright test: load the site, then switch the browser **offline**, run the full flow with a synthetic fixture, and assert it succeeds. A second online run records every request and asserts: all same-origin, all GET, none after file selection, and no request contains the fixture's canary string. |
| No tracking code ships | No analytics, crash-reporting, ad, HTTP-client or font-download packages. | `tool/check_privacy.dart` in CI: fails if `pubspec.lock` contains a denied package (http, dio, firebase*, sentry*, google_fonts, *analytics*, …) or if source contains network APIs (`HttpClient`, `Socket`, `fetch(`, `XMLHttpRequest`, `WebSocket`, `sendBeacon`). Core additionally forbids `dart:io` and web imports. |
| Chat content is never stored | In-memory only. Picker cache copies are deleted in `finally` and at startup. No logging of message text; errors carry masked shapes only. `android:allowBackup="false"`. On web, nothing but the language preference goes to local storage. | Unit test on the error/diagnostic types; integration test asserts the cache directory is empty after a run. |
| The shared image contains only what the user sees | The export captures the card's own `RepaintBoundary`. | Golden test of the exported PNG (size 1080×1920, no buttons, no hint text). |
| No real chats in the repository | `.gitignore` for `*.zip`, `_chat.txt`, `WhatsApp Chat*`; fixtures must be tiny and carry a `SYNTHETIC` marker. | `tool/check_fixtures.dart` in CI. |

User-facing: a short privacy screen ("your chat never leaves this device — try it in airplane mode"), and a Play "Data safety" declaration of no data collected or shared.

Honest limits: the static host necessarily sees the visitor's IP address when the site loads, like any website. No chat data is involved. The host is Cloudflare Pages; its Web Analytics and any other injected scripts stay switched off, and the CSP plus the Playwright request test would catch them if they were turned on.

The code is published in a public GitHub repository (Q20), so anyone can check these claims.

---

## 11. Testing strategy

| Layer | What | How |
|---|---|---|
| Core unit tests | WhatsApp header parsing, date-order resolution, continuation lines, body classification, system lines, group detection; Instagram mojibake, kinds, thread merge, split zips, HTML detection; zip index incl. zip64 records; text normalisation (each fold in 8.3), laughs (every row of the 8.1 table, positive and negative), custom word including one- and two-letter prefixes and phrases; every stat; rejection of groups, one-sided chats and non-Gregorian exports. | `dart test`, run on the VM **and** on Chrome (`-p chrome`) to catch JS number and RegExp differences. |
| Fixture matrix | WhatsApp: {Android, iOS} × {en, ar} × {12h, 24h} × {with, without media}, plus date-order and digit variants. Each fixture is 5–15 invented lines with a golden expected output. Instagram: tiny JSON threads; zips are built inside the test with `archive`. | Golden comparisons. |
| Round-trip / fuzz | Generate random synthetic chats → serialise in a random supported format → parse → must equal the original. Random garbage lines must never throw. | Seeded generator in `test/generators/`. |
| Stat edge cases | Midnight boundaries, exactly 6 hours, streak ties, window clamping, empty window, one-sided days, silent first days in rolling windows, most-active-day ties, card variant at 89 / 90 / 91 % typed media and with zero media. Fastest replier: bursts (the reply is measured from the last message of A's run, and B's follow-up messages are not replies); gaps of 5 h 59 m vs exactly 6 h; window edge (A's message before the window and B's inside counts, B's before the window does not); ties at the 1-minute and 10 % thresholds; minute-precision data with many 0-minute replies (median 0, both-zero tie, even-count median); 9 vs 10 replies per person. | Hand-built timelines with known answers. |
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
  - full-width "fastest replier" strip, shown whenever the stat is available and **hidden entirely** when it is not (no placeholder text). The layout is a vertical stack with flexible spacing: without the strip, the tiles and gaps grow evenly to fill the 9:16 canvas, so the card stays balanced. Golden tests cover both versions. The strip shows: label «الأسرع ردًا», the winner's name (or "tie"), and "usually within X" in digits. Its sheet shows each person's median reply time with a bar (the faster person's bar is full, the other's is scaled to faster ÷ slower), plus a one-line note explaining how it is measured: the time from the other person's last message to the first reply, ignoring gaps of 6 hours or more, and using the median;
  - footer «اصنع فلاش باك لمحادثتك» (English: "Make a Flashback for your chat").
- Every tile is a button opening a bottom sheet with per-person numbers, or dates for streak and no-message days. Sheets use the sentence builders from 8.4.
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
| M3 | Web: worker build, worker handshake and "open in Safari or Chrome" screen, web picker, `.txt` and iOS zip input, web share, self-hosted assets, CSP, staging deploy. | 3 days | 18–20 Dec | **WhatsApp complete** on Android and on iPhone Safari; Playwright privacy test green. |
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
| Q2 | Accept `.txt` and the iOS zip; read only the chat text entry. | 6.1 |
| Q3 | Android share-target: yes. On the cut list, but not first. | 5, 6.1, 13 |
| Q4 | Anchor on the last message in the export; rolling 7 / 30 / 365 days. Card label «آخر أسبوع / آخر شهر / آخر سنة / كل المحادثة», never a calendar year. | 2, 8, 12 |
| Q5 | A streak day counts if either person wrote. | 8 |
| Q6 | Conversation-start gap N = 6 hours. | 8, 8.2 |
| Q7 | A message containing at least one laugh counts once. Arabic: 3+ consecutive ه, هاها-style, خخخ (3+); two-letter هه does not count. Latin: lol / lmao / lmfao with stretched letters, haha / hehe (2+ repeats). Emoji 😂🤣😆😹💀. | 8.1 |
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
| Fastest replier | Decided stat (definition in 8). When unavailable, the strip is **hidden entirely**, with no placeholder text on the shareable card. | 8, 12 |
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
