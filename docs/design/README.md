# Design reference (from the design canvas, 2 Dec 2026)

These HTML files are the approved screen designs, exported from the design canvas. They are
REFERENCE ONLY — not app code. Read them for layout, sizes, colors, copy and behaviour.
They use a small template syntax (`{{value}}`, `<sc-for>`, `<sc-if>`) and a `support.js` that
is not included; the data shown in `renderVals()` is sample data. All names and numbers are
invented ("أرقام تجريبية").

| File | Screen |
|---|---|
| 01-home.html | Home — Instagram card FIRST, then WhatsApp; on-device privacy line |
| 02-instagram-guide.html | Instagram export guide (button to Accounts Center, 3 choices) |
| 03-whatsapp-guide.html | WhatsApp export guide, Android / iPhone toggle, «نقل الدردشة», advanced-chat-privacy hint |
| 04-setup.html | «قبل أن نبدأ»: names or nicknames, هو/هي per side, period, optional custom word |
| 05-analyzing.html | Progress while analysing («نحلل محادثتكم…»), cancel |
| 06-instagram-pick-chat.html | Pick one Instagram conversation (search, sorted list, groups disabled) |
| 07-summary-whatsapp-typed.html | Result card, WhatsApp, typed export (photos+stickers, voice) |
| 08-summary-instagram.html | Result card, Instagram (reels) |
| 09-summary-whatsapp-untyped.html | Result card, WhatsApp, untyped export (media total + most active day) |
| 10–16 error-*.html | Error screens: HTML export, group, not a chat, one-sided, calendar, missing part, unsupported browser (web) |
| 17-app-icon-sizes.html | App icon "memory bubble" at all sizes |

Result screen rules (also in docs/plan.md §12): the hint line above the card and the
"Share to story" button below it are NOT part of the exported image; the fastest-replier strip
is hidden when unavailable; each tile opens a bottom sheet; first-open reveal animation.

Not in the designs: the two sample chips under the sources on the home screen, and the
"sample chat" badge on a sample's card (docs/plan.md §3.7).

These designs are for a phone. On the website, windows wider than 480 px have other layouts
(docs/plan.md §3.6); on a desktop page the bottom sheet's content is in a pane beside the card,
and the hint line is in that pane.

## Copy rule (decided by the owner)

Never say the app "reads" or "looks at" a user's chat (no «نقرأ», «نطّلع», "we read").
Use «نحلل» / «نحسب» ("analyse", "count"). No jokes or filler lines on the analysing screen.
