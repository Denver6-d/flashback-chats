# Bundled font: Rubik

- `Rubik-wght.ttf` is `ofl/rubik/Rubik[wght].ttf` from the official
  [google/fonts](https://github.com/google/fonts/tree/main/ofl/rubik) repository
  (repository HEAD `3be84ecb1cb6f259e6766badc72d86fcb28f5232`, downloaded 2 Dec 2026),
  renamed only because square brackets are awkward in asset paths. The bytes are unchanged.
- It is one variable font with a weight axis from 300 to 900. The app uses the
  weights 400, 500, 700 and 900 (see `lib/theme/typography.dart`).
- `OFL.txt` is the SIL Open Font License that ships with the font. It is bundled
  as an app asset too.

The font is loaded from the app bundle. Nothing is downloaded at runtime
(`google_fonts` is a denied package, see `tool/check_privacy.dart`).
