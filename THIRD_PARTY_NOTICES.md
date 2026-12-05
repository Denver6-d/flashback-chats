# Third-party notices

The code of Flashback Chats is under the MIT licence ([`LICENSE`](LICENSE)).
The app and the website also ship files made by others. Each one keeps its own
licence, and each licence text ships with the file it covers.

## Fonts

| What | Where it ships | Licence | Licence text ships at |
|---|---|---|---|
| Rubik (the app's font), `Rubik-wght.ttf` | App and website | SIL Open Font License 1.1 | [`app/assets/fonts/OFL.txt`](app/assets/fonts/OFL.txt). In the app: the same asset. On the website: `assets/assets/fonts/OFL.txt` |
| Noto Color Emoji | Website only | SIL Open Font License 1.1 | [`app/web/fonts/fallback/notocoloremoji/OFL.txt`](app/web/fonts/fallback/notocoloremoji/OFL.txt). On the website: `fonts/fallback/notocoloremoji/OFL.txt` |
| Noto Sans Symbols | Website only | SIL Open Font License 1.1 | [`app/web/fonts/fallback/notosanssymbols/OFL.txt`](app/web/fonts/fallback/notosanssymbols/OFL.txt). On the website: `fonts/fallback/notosanssymbols/OFL.txt` |
| Noto Sans Symbols 2 | Website only | SIL Open Font License 1.1 | [`app/web/fonts/fallback/notosanssymbols2/OFL.txt`](app/web/fonts/fallback/notosanssymbols2/OFL.txt). On the website: `fonts/fallback/notosanssymbols2/OFL.txt` |
| Noto Sans Arabic | Website only | SIL Open Font License 1.1 | [`app/web/fonts/fallback/notosansarabic/OFL.txt`](app/web/fonts/fallback/notosansarabic/OFL.txt). On the website: `fonts/fallback/notosansarabic/OFL.txt` |
| Noto Sans Math | Website only | SIL Open Font License 1.1 | [`app/web/fonts/fallback/notosansmath/OFL.txt`](app/web/fonts/fallback/notosansmath/OFL.txt). On the website: `fonts/fallback/notosansmath/OFL.txt` |
| Roboto Regular, added by Flutter's web build at `assets/fonts/fallback/Roboto-Regular.ttf` | Website only | Apache License 2.0 | [`app/web/fonts/roboto/LICENSE.txt`](app/web/fonts/roboto/LICENSE.txt). On the website: `fonts/roboto/LICENSE.txt` |
| Material Icons, added by Flutter (`uses-material-design`), `MaterialIcons-Regular.otf` | App and website | Creative Commons Attribution 4.0 | [`app/assets/licenses/MaterialIcons-LICENSE.txt`](app/assets/licenses/MaterialIcons-LICENSE.txt). In the app: the same asset. On the website: `assets/assets/licenses/MaterialIcons-LICENSE.txt` |

Where each licence comes from:

- **Rubik:** the copyright and licence lines are also written inside the font file itself. The `OFL.txt` comes from the google/fonts repository.
- **Noto fonts:** each `OFL.txt` comes from the google/fonts repository. [`app/web/fonts/fallback/LICENSES.md`](app/web/fonts/fallback/LICENSES.md) explains how these fonts are self-hosted.
- **Roboto:** the font file names its licence ("Licensed under the Apache License, Version 2.0"). The text is copied unchanged from the Flutter SDK (`bin/cache/artifacts/material_fonts/roboto_license.txt`), next to the identical font file.
- **Material Icons:** the font file names no licence. The text is copied unchanged from the licence file the Flutter SDK ships next to the font (`bin/cache/artifacts/material_fonts/materialicons_license.txt`). Flutter's build keeps only the icons the app uses.

## Flutter, Dart and their libraries

The app and the website are built with Flutter and Dart. They include code from the Flutter engine and framework, the Dart SDK, and the Dart packages the app uses. On the website this includes CanvasKit and skwasm (the drawing engine, built from Skia, in `canvaskit/`) and the analysis worker (`flashback_worker.js`). The engine also uses HarfBuzz, ICU, FreeType and other libraries.

Flutter writes the licences of all of these into one file, `NOTICES`:

- **On the website:** `assets/NOTICES`.
- **In the app:** `NOTICES.Z` among the app's assets. Flutter's `LicenseRegistry` reads it.

These licences include BSD-3-Clause (Flutter, Dart, Skia), Apache-2.0, MIT and others. Each one is named and given in full in that file.

## The project's own files

These are the project's own work, covered by the MIT licence ([`LICENSE`](LICENSE)):

- **App icon, favicon, website icons:** the "memory bubble" design, with the history arrow inside it ([`docs/design/17-app-icon-sizes.html`](docs/design/17-app-icon-sizes.html), [`app/assets/icon/`](app/assets/icon)).
- **The line icons drawn in the app** ([`app/lib/widgets/fb_icon.dart`](app/lib/widgets/fb_icon.dart)): drawn for this project in its design board ([`docs/design/`](docs/design)) as simple geometric strokes on a 24x24 grid, not taken from an icon library.
- **The two sample chats:** invented by [`tool/gen_demo.dart`](tool/gen_demo.dart).

## Trademarks

Instagram and WhatsApp are trademarks of Meta Platforms, Inc. Their names and the simplified glyphs are used only to identify the source of an export file. This project is not affiliated with or endorsed by Meta.
