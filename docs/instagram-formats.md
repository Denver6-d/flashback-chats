# Instagram export format — VERIFIED on a real export (2 Dec 2026)

Source: the owner's own "Export your information" download (JSON, 578 MB, one zip, 3,926 entries),
inspected ON HIS MACHINE with a PowerShell script that printed only structure and counts — no names,
no message text, no full links ever left the machine. Nothing from it is committed.
Fixtures for M4 must be INVENTED to match the shapes below.

## 1. The download

- Meta now calls the page «تصدير معلوماتك» / "Export your information" (not «تنزيل معلوماتك»).
  Ready exports are listed under «النشاط الحالي»; the blue «إنشاء ملف تصدير» starts a NEW request.
  The download link expires after 4 days. Meta may ask for the account password before downloading.
- The owner's export contained EVERY category (ads_information, connections, logged_information, media,
  personal_information, preferences, security_and_login_information, your_instagram_activity,
  apps_and_websites_off_of_instagram) even though the guide says "messages only". The app must not care.
- Size is dominated by media inside the threads. Never inflate anything but message JSON.
- The date range shown was one year; users will often forget "All time" — the guide must stress it.

## 2. Paths

- Conversations: `your_instagram_activity/messages/inbox/<thread_folder>/message_<N>.json`
- Also inside `messages/`: `ai_conversations.json` (Meta AI chats), `message_requests/`, `photos/` → IGNORE all.
- Inside a thread folder: `message_N.json`, `audio/*.mp4` (most voice notes) and `audio/*.ogg`,
  `photos/*.jpg|png|webp` (some photo files have no extension), `videos/*.mp4`.
- 62 threads, 69 JSON files: one long chat was split into 8 files. **Each file holds at most 10,000
  messages**, and inside each file messages are **newest first**. Merge all `message_*.json` of a
  thread, then sort by `timestamp_ms` ascending.
- 5 of 62 threads had more than 2 participants → groups (reject politely). See §7: Meta AI is not a
  participant.
- A thread is known by its folder, never by its `title`: two threads can have the same title.

## 3. JSON shape

Top level: `participants` (array of `{name}`), `messages` (array), `title` (string),
`is_still_participant` (bool), `thread_path` (string), `magic_words` (null).

Per message (counts from the biggest file, 10,000 messages):

| Key | Present | Meaning |
|---|---|---|
| sender_name | 10000 | sender (mojibake, see §4) |
| timestamp_ms | 10000 | epoch milliseconds |
| is_geoblocked_for_viewer | 10000 | ignore |
| is_unsent_image_by_messenger_kid_parent | 9867 | ignore |
| content | 9204 | text OR a system line (see §5) |
| audio_files | 120 | voice note(s): `[{uri, creation_timestamp}]` |
| photos | 114 | photos: `[{uri, creation_timestamp?}]` |
| share | 52 | `{link?, share_text?, original_content_owner?, profile_share_name?, profile_share_username?}` |
| reactions | 46 | `[{reaction, actor, timestamp?, sticker_reaction?}]` → ignore (reactions stat rejected) |
| videos | 10 | `[{uri, creation_timestamp?}]` |
| call_duration | 2 | call (see §5) |

There is NO `type` field. Classify by which keys exist.
Stickers: not identified; 11 `.webp` photos (never with text) may be stickers [TO VERIFY]. Count them as photos.

## 4. Text encoding

8,926 of 9,204 `content` values were latin1-mojibake. Fix = take each UTF-16 code unit as a byte
(latin1) and decode the bytes as UTF-8. Apply to `content`, `sender_name`, participant names,
`share_text`, reaction strings. If the bytes are not valid UTF-8, keep the original string.

## 5. Shares, reels and system lines (across all 62 threads)

`share.link` shapes (top):

| Shape | Count | Kind |
|---|---|---|
| `www.instagram.com/reel/<id>` | 740 | **reel** ← the reels stat counts exactly these |
| `www.instagram.com/p/<id>` | 206 | post (not a reel) |
| `www.instagram.com/stories/<user>/<id>` | 94 | story |
| `media0..4.giphy.com/...` | 296 | GIF |
| `youtu.be/...`, `youtube.com/...` | 28 | external link |
| `www.instagram.com/<x>/<x>` | 15 | other Instagram link (profile etc.) |
| `t.me`, `vt.tiktok.com`, other hosts | few | external link |

15 shares had no link (only `share_text`). Reel rule: host ends with `instagram.com` AND the first
path segment is `reel` or `reels`. Count a reel once per message.

System lines live in `content` and come in BOTH languages within the same export:

| Content (names replaced by <NAME>) | Meaning | Count as message? |
|---|---|---|
| `تم إرسال مرفق بواسطة ⟦RLM⟧⟦LRM⟧<NAME>⟦LRM⟧⟦RLM⟧.` | the other side sent an attachment (usually with a share) | yes, as the attachment/share — never as text |
| `لقد أرسلتَ مرفقًا.` | you sent an attachment | yes, as the attachment/share — never as text |
| `Liked a message` | reaction | **no** |
| `Reacted 😂 to your message ` (note trailing space; any emoji) | reaction | **no** |
| `Audio call ended`, `Video chat ended` (with call_duration) | call | **no** |
| `You missed an audio call`, `You missed a video chat` | call | **no** |
| `You started an audio call` | call | **no** |

Expect Arabic equivalents of the English call/reaction lines and English equivalents of the Arabic
attachment lines in other exports [TO VERIFY]; match exact templates, allow any name/emoji inside,
and keep a list that is easy to extend.

## 6. Laughs observed (owner's culture, Iraq)

`😭` repeated (😭😭😭, 😭😭😭😭…) is extremely common and is used as LAUGHTER, not sadness, in
these chats (thousands of times).

**Owner decision (2 Dec 2026): every 😭 counts as a laugh, even a single one — for BOTH WhatsApp and
Instagram.** Add 😭 to the laugh emoji list (😂🤣😆😹💀😭). The usual rule still applies: a message
counts as one laugh however many laugh signs it contains.

## 7. Meta AI inside a 1:1 chat — VERIFIED (3 Dec 2026)

Source: a diagnostic run on the owner's real export. It printed only hashed names and counts, plus the
fixed name "Meta AI"; nothing else left the machine.

- Either person can call Meta AI inside a chat. It then writes like any sender, with
  `sender_name` = `Meta AI`.
- In the owner's long chat (8 files), every `message_N.json` lists exactly **2** `participants`, but there
  are **3** distinct `sender_name` values: the two people (about 40,000 messages each) and `Meta AI`
  (45 messages). Counting senders made the app refuse this chat as a group.

Owner decisions (3 Dec 2026):

- 1:1 or group is decided by the `participants` of the **newest** file (`message_1.json`) without
  `Meta AI`: exactly 2 → 1:1, more → group. The number of distinct senders does not matter.
- Messages by `Meta AI`, or by any sender who is not in that list, are left out of **all** stats, as if
  they were not in the file. They do not start, answer or interrupt anything.
- `Instagram User` (a deleted account) is a normal participant.

Not seen yet [TO VERIFY]: `Meta AI` listed in `participants` (handled the same way), and whether its name
is translated in other languages.
