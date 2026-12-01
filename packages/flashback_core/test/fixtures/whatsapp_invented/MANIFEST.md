# Invented WhatsApp fixtures — SYNTHETIC

Every file in this folder was written by hand for the tests. None of it comes from a phone or
from any conversation. Names (`Sara Test`, `Omar Test`, `Khalid Test`) and all text are invented.

These files cover formats that are **not yet verified** on a real phone, or situations the
verified fixtures do not contain. Their line shapes follow public descriptions of the format and
`docs/whatsapp-formats.md`; they prove what the parser does, not what WhatsApp writes.

Invisible characters used: U+200E (LRM) and U+202F (NNBSP). Line endings are LF.

| File | What it exercises |
|---|---|
| ios_en_media_12h.txt | iPhone, English, 12-hour clock, `<attached: …>` lines, midnight and noon, edited marker, a call |
| android_en_24h.txt | Android, 24-hour clock, day-first dates with a 4-digit year, an `AUD-` audio file |
| android_en_group.txt | A three-person group with a "created group" system line: must be rejected |
| android_en_group_no_system.txt | A three-person chat over three days with no system line; each person has 5 messages on 3 days: must be rejected |
| android_en_one_sender.txt | Only one person wrote: must be rejected |
| android_en_pasted_header.txt | Pasted chat lines inside a message (two from the past, one from the future): must stay message text |
| android_en_pasted_third_person.txt | A 1:1 chat with a pasted block of 4 lines from a third person on one day: must be accepted, the block stays message text |
| android_en_ambiguous_scored.txt | No date component above 12; the order is settled by the backwards-jump score |
