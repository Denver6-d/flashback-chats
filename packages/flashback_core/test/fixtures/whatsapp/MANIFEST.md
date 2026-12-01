# WhatsApp fixtures — SYNTHETIC

Every file in this folder comes from a throwaway TEST conversation created on 1 Dec 2026
between two of the developer's own phones for format verification. It contains no real
conversation. Names, contact names and map coordinates were replaced:

- the two participants → `Omar` / `سارة` (Android exports), `عمر🥷🏻💞.` / `ًسارة💞.` (iOS export)
- the shared contact card → `خالد.vcf`
- map coordinates → `33.312805,44.361488`

Everything else (timestamps, invisible characters, line breaks, trailing spaces, placeholders)
is byte-for-byte what WhatsApp wrote. Do not "clean" these files.

| File | Phone | WhatsApp language | Export mode |
|---|---|---|---|
| android_ar_nomedia.txt | Android | Arabic (Arabic-Indic digits) | without media |
| android_ar_media.txt | Android | Arabic (Arabic-Indic digits) | with media (text file only) |
| android_en_nomedia.txt | Android | English | without media |
| android_en_media.txt | Android | English | with media (text file only) |
| ios_ar_nomedia.txt | iPhone | Arabic (Western digits) | without media (only the test part of the chat) |

All five describe the same sequence of test messages, so their parsed results must agree
except where the format itself loses information (see docs/whatsapp-formats.md).
