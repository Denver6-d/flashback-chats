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

- Done: the WhatsApp parser and stats; the Android app's WhatsApp flow (guide, file picking or sharing from WhatsApp, setup, background analysis, result card with bottom sheets, share to story); the website's WhatsApp flow (analysis in a Web Worker, self-hosted fonts and renderer, strict Content-Security-Policy, share to story); Instagram on both (one or more `.zip` parts, list of conversations, reels).
- Next: the owner's tests with a real Instagram export, then the public release of the website.

## Test data

All test data is **synthetic**: small invented chats, plus sanitized exports of a throwaway test conversation between the developer's own phones, used to pin down the exact export formats. No real chat export is ever used or committed. Every fixture folder has a `MANIFEST.md` marked `SYNTHETIC` that explains where its files come from, and CI enforces this.

## Layout

```
packages/flashback_core   pure-Dart parsers and stats (no Flutter, no I/O, no network)
packages/flashback_worker the website's analysis Web Worker (the core, compiled to JavaScript)
app/                      Flutter app (Android + web)
app/web/_headers          the website's security headers (Content-Security-Policy and others)
e2e/                      Playwright tests of the built website, including the privacy proof
tool/                     privacy, fixture and APK-permission checks; the website build
docs/plan.md              product and technical plan
docs/design/              approved screen designs (reference only)
docs/phrases-preview.md   every generated Arabic and English sentence, for copy review
docs/web-preview.md       run the built website on your PC and open it from your phone
docs/deploy-cloudflare.md deploy the website to Cloudflare Pages (done by hand, by the owner)
docs/instagram-formats.md verified format of Instagram exports (structure only)
docs/instagram-real-test.md how the owner tests with a real Instagram export, privately
```

## Working on it

```
flutter pub get                                   # once, from the repository root
cd packages/flashback_core && dart test -p vm,chrome
cd app && flutter analyze && flutter test
dart run tool/check_privacy.dart                  # from the root
dart run tool/check_apk_permissions.dart          # builds the release APK and checks its permissions
cd packages/flashback_worker && dart test -p chrome
dart run tool/build_web.dart                      # the website, into app/build/web
cd e2e && npm ci && npx playwright test           # the website's end-to-end and privacy tests
```

- Golden images of the card (`app/test/goldens`) have one source of truth, the CI's Linux runner: they are compared pixel-exactly there and skipped elsewhere. To update them, push to the `update-goldens` branch (`.github/workflows/goldens.yml`) and commit the images it produces.
- After changing a phrase builder, run `dart run tool/gen_phrases_preview.dart` in `app/`; a test fails while `docs/phrases-preview.md` is out of date.
