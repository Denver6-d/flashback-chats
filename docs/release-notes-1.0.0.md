**Draft.** Notes for the first GitHub Release, used by `docs/release-android.md`. Fill in the checksum before publishing, and delete this line.

## Flashback Chats 1.0.0 · فلاش باك

The story of one chat, in numbers: a single card for a WhatsApp or Instagram conversation between two people, made on your phone.

**Website (iPhone, laptop, any browser):** https://flashback-chats.pages.dev

### What it does

- One exported chat in, one 9:16 card out: messages and who wrote more, reels or media shared, longest daily streak, laughs, voice notes or the busiest day, who starts conversations, silent days, a word of your choice, and who replies faster.
- Every tile opens its details. "Share to story" hands the card image to Android's share sheet.
- WhatsApp: the `.zip` (or `.txt`) of "Export chat", picked from the phone or shared straight from WhatsApp. Instagram: the `.zip` parts of "Export your information" in JSON format.
- No file at hand? The home screen has two sample chats to try.
- Arabic and English.

### Privacy

- The app has **no internet permission**. Everything is analysed on the phone; nothing is uploaded, because nothing can be.
- No accounts, no analytics, no ads. The only file the app writes is the card image you choose to share.

### Install

1. Download `flashback-chats-1.0.0.apk` below, on an Android phone (Android 7 or newer).
2. Open it, and allow your browser or file manager to install apps when Android asks.

SHA-256: `PUT-THE-CHECKSUM-HERE`

### Known limits

- One-to-one chats only: group chats are not supported.
- WhatsApp exports from an iPhone in English, and exports made with media on an iPhone, have not been checked against a real export yet.
- An Instagram export must be in JSON format (not HTML), and all its parts must be picked together.
