# Testing Instagram with your own real export

Only you do this test, on your own devices. Your export never goes into this
repository, into a chat with an assistant, or to any website: the app works on
the file inside your browser or phone.

**Do not send anyone screenshots of the result or the list of conversations.**
When something looks wrong, describe it in words and numbers (see the end).

## Before you start

- The export must be in **JSON**, with **Messages** and the date range **All
  time**. Keep the `.zip` as it arrived; do not unzip it.
- If Instagram gave you several `.zip` files, keep them all in one folder.

## A. On the PC, in Chrome

1. Deploy the new build first (`docs/deploy-cloudflare.md`), then open
   https://flashback-chats.pages.dev in Chrome. To test before deploying, open
   `http://localhost:8080` instead (`docs/web-preview.md`, steps 1 and 2).
2. To see for yourself that nothing is sent: press **F12** → **Network** tab,
   then tick **Preserve log**. Load the page, then press the 🚫 button to clear
   the list.
3. Choose **Instagram** → **I have the file, pick it**. Pick the `.zip` from
   Downloads. With several parts, select them all at once (Ctrl+click).
4. The Network list must stay **empty** until the end of the test. Only the
   "Open the export page" button opens another site, and only if you press it.
5. Even stricter: after the page has loaded, set the Network tab to
   **Offline**, then pick the file. Everything must still work.

## B. On Android, with the APK

1. Install `app/build/app/outputs/flutter-apk/app-release.apk`.
2. Copy the `.zip` to the phone (for example over USB, into Download). You need
   free space for it **twice**: Android gives the app its own copy.
3. Turn on **Airplane mode** if you like: the app has no internet permission
   anyway.
4. **Instagram** → **I have the file, pick it** → choose the file or files. A
   large file takes a while to copy; the button shows "Preparing the file…".
5. After you leave the list of conversations, the copy must be gone: Settings →
   Apps → Flashback → Storage → **Cache** should be small again.

On an iPhone, use the website in Safari and pick the file in the Files app.

## What to check

**The list of conversations**

- [ ] The number of conversations is about right. Your format check found 62.
- [ ] Names are readable: Arabic, Kurdish and emoji, no "Ø³Ø§" characters.
- [ ] The longest chats are at the top.
- [ ] Each chat has the **other** person's name, never yours.
- [ ] Groups are dimmed and marked as groups (you found 5; fewer is right if
      Meta AI was the third name in one of them). Tapping one shows the group
      screen, and the list is still there afterwards.
- [ ] Your longest chat, where Meta AI wrote, is **not** marked as a group.
- [ ] Deleted accounts say "Deleted account".
- [ ] No chat says "Part missing" when you picked every part.
- [ ] Searching finds a chat by part of its name.

**The setup screen of a long chat**

- [ ] Both names are right.
- [ ] It opens within a few seconds. Note the time for your longest chat.

**The card** (choose "Whole chat")

- [ ] The total is close to what you expect (your longest chat: 8 files, so
      between 70,000 and 80,000 entries, calls and reactions included).
- [ ] **Reels**: the number is plausible. Your format check counted 740 reel
      links over **all** chats, so one chat must have fewer.
- [ ] **Laughs**: high, because every 😭 counts. Neither person at 0.
- [ ] **Voice notes**: plausible for both people.
- [ ] **Reply share**: both between 0% and 100%. Open the tile: the longest
      wait names the person who replied late, and the date makes sense.
- [ ] **Who starts**: not wildly one-sided unless that is true.
- [ ] The first and last date at the bottom are right. Messages just after
      midnight are on the right day (the app uses your device's time zone).
- [ ] A word you often use gives a plausible count.
- [ ] "Share to story" works, and the image is the card only.

**Files it must refuse politely**

- [ ] An HTML export → "You picked an HTML file".
- [ ] Only one part of several → the cut chat says "Part missing", or the
      "a part seems to be missing" screen appears.
- [ ] Some other `.zip` → "This file is not a chat".

## What the tests could not check

These depend on real exports, so please look at them:

1. **Lines that Instagram writes in Arabic** for reactions and calls. Only the
   English ones are known. If the counts of a chat with many reactions look too
   high, such lines are probably being counted as messages.
2. **Missing oldest part.** If the last file of a long chat is missing (you
   picked 1 and 2, but 3 exists), the app cannot know. The first date on the
   card is then too late.
3. **How Instagram splits exports into parts**, and what it names them.
4. **The "Open the export page" button.** Check that it lands on "Export your
   information"; Meta changes such links.
5. **Deleted accounts**: whether they are always called "Instagram User".
6. **Stickers** count as photos, or not at all. They do not appear on the card.

## How to report a problem without sharing anything private

Write: which screen, what you expected, what you saw, as numbers. For example:
"longest chat: total 79,812, I expected about 78,000; reels 312". If a line
written by Instagram is counted as a message, send only the fixed words of that
line, with any name replaced by `<NAME>`; it is added to one list in
`packages/flashback_core/lib/src/instagram/ig_system_lines.dart`.
