# Instagram fixtures: SYNTHETIC

Every file here is **SYNTHETIC**: invented for the tests, in the shape that
`docs/instagram-formats.md` documents (the keys, the text encoding, newest
message first). No name, text, link or id comes from a real export.

| File | What it checks |
|---|---|
| `mojibake_message_1.json` | Text encoding: Arabic, Kurdish, emoji; two texts that must stay unchanged |
| `split_message_1.json` to `_3` | One conversation over three files, `message_1` the newest |
| `group_message_1.json` | Three participants |
| `shares_message_1.json` | Every documented shape of a shared link; shares without a link; a typed comment with a share |
| `system_message_1.json` | Every documented line that Instagram writes itself, and typed lines that only look similar |
| `media_message_1.json` | Voice, photo (`.webp` too), video, caption, call, empty message, empty lists |
| `deleted_message_1.json` | A deleted account, "Instagram User" |
| `html_message_1.html` | The HTML export |

Zips are built inside the tests from these files.
