# Self-hosted fallback fonts

The Flutter web engine draws characters that the bundled Rubik font does not
have (emoji, symbols, some Arabic-script letters) with Noto fonts that it would normally download from
`https://fonts.gstatic.com/s/`. The website serves these files itself instead:
`app/web/flutter_bootstrap.js` sets `fontFallbackBaseUrl` to this folder, and
the Content-Security-Policy forbids every other origin.

The files keep the engine's own relative paths, so the engine finds them
unchanged. They were copied from fonts.gstatic.com by
`tool/fetch_fallback_fonts.dart` (run it again after a Flutter upgrade: the
engine's list of paths can change). Nothing in this folder is modified.

| Folder | Font | Licence |
|---|---|---|
| `notocoloremoji/` | Noto Color Emoji, 10 slices | SIL Open Font License 1.1, `notocoloremoji/OFL.txt` |
| `notosanssymbols2/` | Noto Sans Symbols 2, 6 slices | SIL Open Font License 1.1, `notosanssymbols2/OFL.txt` |
| `notosanssymbols/` | Noto Sans Symbols | SIL Open Font License 1.1, `notosanssymbols/OFL.txt` |
| `notosansarabic/` | Noto Sans Arabic (Kurdish and other letters Rubik lacks) | SIL Open Font License 1.1, `notosansarabic/OFL.txt` |
| `notosansmath/` | Noto Sans Math | SIL Open Font License 1.1, `notosansmath/OFL.txt` |

Roboto, which the engine needs at start, is not here: `flutter build web
--no-web-resources-cdn` bundles it under `assets/fonts/fallback/`. Its
licence (Apache 2.0) ships at `fonts/roboto/LICENSE.txt`; see
`THIRD_PARTY_NOTICES.md` at the repository root.

The licence texts come from the official
[google/fonts](https://github.com/google/fonts/tree/main/ofl) repository.

Characters in other scripts (for example Chinese or Hindi names) are not
covered: the engine asks this site for a font it does not have, gets a 404,
and draws an empty box. It never asks another site.
