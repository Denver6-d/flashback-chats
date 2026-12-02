# Flashback Chats · فلاش باك

Wrapped-style stats for **one** exported WhatsApp or Instagram chat between two people: total messages, longest streak, laughs, voice notes, who starts the conversation, fastest replier, a word of your choice, and more. The result is a single 9:16 card you can share to your story.

It is a Flutter app for Android, and the same code runs as a website for iPhone users. The interface is in Arabic (default) and English.

## Privacy: your chat never leaves your device

- All parsing and analysis happen on your phone or in your browser. There is no server.
- The Android app has **no internet permission**; CI fails the build if one appears.
- The website loads only its own files, and its Content-Security-Policy blocks requests to any other host.
- No analytics, no crash reporting, no ads, no accounts.
- Nothing is stored. The only file the app writes is the card image you choose to share.

The privacy checks live in [`tool/`](tool/) and run on every push.

## Status

In development. Nothing is released yet. The plan is in [`docs/plan.md`](docs/plan.md).

- Done: the WhatsApp parser and stats, and the Android app's WhatsApp flow (guide, file picking, setup, background analysis, result card with bottom sheets, share to story).
- Next: the website (Web Worker, browser file picking, Content-Security-Policy), then Instagram.

## Test data

All test data is **synthetic**: small invented chats, plus sanitized exports of a throwaway test conversation between the developer's own phones, used to pin down the exact export formats. No real chat export is ever used or committed. Every fixture folder has a `MANIFEST.md` marked `SYNTHETIC` that explains where its files come from, and CI enforces this.

## Layout

```
packages/flashback_core   pure-Dart parsers and stats (no Flutter, no I/O, no network)
app/                      Flutter app (Android + web)
tool/                     privacy, fixture and APK-permission checks
docs/plan.md              product and technical plan
docs/design/              approved screen designs (reference only)
docs/phrases-preview.md   every generated Arabic and English sentence, for copy review
```

## Working on it

```
flutter pub get                                   # once, from the repository root
cd packages/flashback_core && dart test -p vm,chrome
cd app && flutter analyze && flutter test
dart run tool/check_privacy.dart                  # from the root
dart run tool/check_apk_permissions.dart          # builds the release APK and checks its permissions
```

- Golden images of the card (`app/test/goldens`) are made on Windows with `flutter test --update-goldens` and compared pixel-exactly there; other systems compare them block by block.
- After changing a phrase builder, run `dart run tool/gen_phrases_preview.dart` in `app/`; a test fails while `docs/phrases-preview.md` is out of date.
