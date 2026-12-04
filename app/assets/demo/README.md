# Sample chats — SYNTHETIC

The two files here are what "try a sample" on the home screen opens. They are
**invented**: `tool/gen_demo.dart` writes every message from fixed word lists
and a seeded number generator. No real person, chat, phone number or address
is in them; the only links are reel links with made-up ids.

| File | What it is |
|---|---|
| `whatsapp_demo.zip` | A WhatsApp export as an Android phone with Arabic WhatsApp writes it, without media (`docs/whatsapp-formats.md`): one `.txt` in a zip. |
| `instagram_demo.zip` | An Instagram export with one 1:1 thread (`docs/instagram-formats.md`): `your_instagram_activity/messages/inbox/<folder>/message_1.json`. |

Both are between «المستخدم 1» and «المستخدم 2», over four months.

Never edit them by hand. Change the generator and run, from the repo root:

    dart run tool/gen_demo.dart

`app/test/demo_samples_test.dart` fails when the files differ from what the
generator writes.
