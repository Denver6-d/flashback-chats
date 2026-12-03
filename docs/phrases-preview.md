# Phrases preview — for copy review

**Generated file.** Do not edit it by hand: change the phrase builders in
`app/lib/phrases/` and run `dart run tool/gen_phrases_preview.dart` in `app/`.

Every sentence the app can generate for the result card and its bottom
sheets, in Arabic and English. Sample people: **علي** (هو) and **سارة** (هي);
in English **Ali** (he) and **Sara** (she). Sample values: 0, 1, 2, 3, 11, 100, 101.
Fixed screen texts (buttons, guides, errors) are not listed here: they are in
`app/lib/l10n/app_ar.arb` and `app_en.arb`.

## Rules the builders follow

- **On the card:** always Western digits. Exception: 1 and 2 use the Arabic
  forms that have no numeral («يوم واحد», «يومان»), and 0 is «ولا يوم».
- **In a sentence (Arabic):** numbers in words up to 100, digits above.
  Every sentence puts the number after «بفارق», «خلال» or «إلى», so the number
  is always in the same case.
- **Noun after digits:** by the last two digits: 3 to 10 take the plural
  («103 أيام»), 11 to 99 the singular with tanween («111 يومًا»), 00 to 02 the
  plain singular («200 يوم»).
- **He / she:** Arabic verbs agree with each person («أرسل / أرسلت»,
  «ضحك / ضحكت», «بدأ / بدأت», «يرد / ترد»). English verbs do not change.
- **Never** "we read / look at your chat": the app analyses and counts.

## Please check

1. The design sample writes «1,204 ضحكة». By the rule above the app writes
   «1,204 ضحكات» (a number ending in 04). Say if you prefer the singular after
   every large number.
2. «بفارق خمس وعشرين رسالة» is the "difference" wording used for every
   who-has-more sentence. It replaced a direct object («أرسل علي 25 رسالة
   أكثر»), which reads as "25 times more".
3. Media and reels are counted with «مرة» and «مقطع» in sentences («بفارق 106
   مرات», «بفارق 660 مقطعًا»), while the headline keeps «586 صورة وستيكر» and
   «1,700 ريلز» as designed.
4. Texts that are not in the designs: the tie and "nothing in this period"
   sentences, and «وصلتم إلى … في يوم واحد!» (the design has «612 رسالة في يوم
   واحد!»).
5. New on 2 Dec 2026, after the phone test:
   - a reply time under one minute reads «أقل من دقيقة»;
   - the photos-and-stickers headline follows the number rules: «ولا صورة
     ولا ستيكر», «صورة أو ستيكر واحد», «صورتان أو ستيكران», «3 صور
     وستيكرز», «11 صورة وستيكر». The forms for 0, 1 and 2 are new wording;
   - «ريلز» is treated as a word that does not change («3 ريلز», «11 ريلز»),
     with «ريلز واحد» and «مقطعا ريلز» for 1 and 2.
6. New on 3 Dec 2026, the share of replies within an hour:
   - the card strip is «97% خلال ساعة» / "97% within an hour" (your wording);
   - the two lines under each person's bar («وقت رده / ردها المعتاد أثناء
     المحادثة», «أطول انتظار قبل رد علي», which names the person who replied
     late), the note, the tie sentence and the sentence for close shares («…
     فحُسمت بعدد الردود بعد أكثر من 24 ساعة») are new wording;
   - 100% is shown only when every reply came within the hour, and 0% only
     when none did; anything between reads 1% to 99%;
   - the "no starts" sentence lost «لم يتوقف الكلام 6 ساعات كاملة»: it is no
     longer the rule.

## 1. Counts

### Arabic, inside a sentence

| العدد | رسالة (مؤنث) | يوم (مذكر) | مرة | دقيقة | ساعة | مقطع |
|---|---|---|---|---|---|---|
| 0 | لا رسائل | لا أيام | لا مرات | لا دقائق | لا ساعات | لا مقاطع |
| 1 | رسالة واحدة | يوم واحد | مرة واحدة | دقيقة واحدة | ساعة واحدة | مقطع واحد |
| 2 | رسالتين | يومين | مرتين | دقيقتين | ساعتين | مقطعين |
| 3 | ثلاث رسائل | ثلاثة أيام | ثلاث مرات | ثلاث دقائق | ثلاث ساعات | ثلاثة مقاطع |
| 11 | إحدى عشرة رسالة | أحد عشر يومًا | إحدى عشرة مرة | إحدى عشرة دقيقة | إحدى عشرة ساعة | أحد عشر مقطعًا |
| 12 | اثنتي عشرة رسالة | اثني عشر يومًا | اثنتي عشرة مرة | اثنتي عشرة دقيقة | اثنتي عشرة ساعة | اثني عشر مقطعًا |
| 20 | عشرين رسالة | عشرين يومًا | عشرين مرة | عشرين دقيقة | عشرين ساعة | عشرين مقطعًا |
| 21 | إحدى وعشرين رسالة | واحد وعشرين يومًا | إحدى وعشرين مرة | إحدى وعشرين دقيقة | إحدى وعشرين ساعة | واحد وعشرين مقطعًا |
| 25 | خمس وعشرين رسالة | خمسة وعشرين يومًا | خمس وعشرين مرة | خمس وعشرين دقيقة | خمس وعشرين ساعة | خمسة وعشرين مقطعًا |
| 99 | تسع وتسعين رسالة | تسعة وتسعين يومًا | تسع وتسعين مرة | تسع وتسعين دقيقة | تسع وتسعين ساعة | تسعة وتسعين مقطعًا |
| 100 | مئة رسالة | مئة يوم | مئة مرة | مئة دقيقة | مئة ساعة | مئة مقطع |
| 101 | 101 رسالة | 101 يوم | 101 مرة | 101 دقيقة | 101 ساعة | 101 مقطع |

### On the card and in sheet rows

| n | رسالة | يوم | مرة | ضحكة | رسالة صوتية | دقيقة | English |
|---|---|---|---|---|---|---|---|
| 0 | ولا رسالة | ولا يوم | ولا مرة | ولا ضحكة | ولا رسالة صوتية | ولا دقيقة | 0 messages / 0 days / 0 times |
| 1 | رسالة واحدة | يوم واحد | مرة واحدة | ضحكة واحدة | رسالة صوتية واحدة | دقيقة واحدة | 1 message / 1 day / 1 time |
| 2 | رسالتان | يومان | مرتان | ضحكتان | رسالتان صوتيتان | دقيقتان | 2 messages / 2 days / 2 times |
| 3 | 3 رسائل | 3 أيام | 3 مرات | 3 ضحكات | 3 رسائل صوتية | 3 دقائق | 3 messages / 3 days / 3 times |
| 11 | 11 رسالة | 11 يومًا | 11 مرة | 11 ضحكة | 11 رسالة صوتية | 11 دقيقة | 11 messages / 11 days / 11 times |
| 100 | 100 رسالة | 100 يوم | 100 مرة | 100 ضحكة | 100 رسالة صوتية | 100 دقيقة | 100 messages / 100 days / 100 times |
| 101 | 101 رسالة | 101 يوم | 101 مرة | 101 ضحكة | 101 رسالة صوتية | 101 دقيقة | 101 messages / 101 days / 101 times |
| 47 | 47 رسالة | 47 يومًا | 47 مرة | 47 ضحكة | 47 رسالة صوتية | 47 دقيقة | 47 messages / 47 days / 47 times |
| 1204 | 1,204 رسائل | 1,204 أيام | 1,204 مرات | 1,204 ضحكات | 1,204 رسائل صوتية | 1,204 دقائق | 1,204 messages / 1,204 days / 1,204 times |
| 12480 | 12,480 رسالة | 12,480 يومًا | 12,480 مرة | 12,480 ضحكة | 12,480 رسالة صوتية | 12,480 دقيقة | 12,480 messages / 12,480 days / 12,480 times |

## 2. Card labels

| العربية | English |
|---|---|
| آخر أسبوع | Last week |
| آخر شهر | Last month |
| آخر سنة | Last year |
| كل المحادثة | Whole chat |
| واتساب | WhatsApp |
| إنستغرام | Instagram |
| صور وستيكرز أرسلتموها لبعض | Photos and stickers you shared |
| وسائط أرسلتموها لبعض | Media you shared |
| ريلز أرسلتموها لبعض | Reels you shared |
| أطول سلسلة | Longest streak |
| ضحكات | Laughs |
| صوتيات | Voice notes |
| أكثر يوم | Busiest day |
| يبدأ أكثر / تبدأ أكثر / من يبدأ أكثر | Starts more / Starts more |
| أيام الانقطاع | Silent days |
| «صباح الخير» | “good morning” |
| الأسرع ردًا | Fastest reply |
| تعادل | Tie |
| اصنع فلاش باك لمحادثتك | Make a Flashback for your chat |
| علي و سارة | Ali & Sara |

## 3. Card values

### Longest streak, custom word, replies within an hour

| n | أطول سلسلة | الكلمة | الأسرع ردًا (نسبة) | English |
|---|---|---|---|---|
| 0 | ولا يوم | ولا مرة | 0% خلال ساعة | 0 days / 0 times / 0% within an hour |
| 1 | يوم واحد | مرة واحدة | 1% خلال ساعة | 1 day / 1 time / 1% within an hour |
| 2 | يومان | مرتان | 2% خلال ساعة | 2 days / 2 times / 2% within an hour |
| 3 | 3 أيام | 3 مرات | 3% خلال ساعة | 3 days / 3 times / 3% within an hour |
| 11 | 11 يومًا | 11 مرة | 11% خلال ساعة | 11 days / 11 times / 11% within an hour |
| 100 | 100 يوم | 100 مرة | 100% خلال ساعة | 100 days / 100 times / 100% within an hour |
| 101 | 101 يوم | 101 مرة | — | 101 days / 101 times |

### Days without messages (tile, then sheet headline)

| الأيام / النافذة | الخانة | عنوان التفاصيل | English |
|---|---|---|---|
| 0 / 365 | ولا يوم | ولا يوم واحد | None · No silent days |
| 1 / 365 | 1 فقط | يوم واحد فقط | 1 only · Only 1 day |
| 2 / 365 | 2 فقط | يومان فقط | 2 only · Only 2 days |
| 3 / 365 | 3 فقط | 3 أيام فقط | 3 only · Only 3 days |
| 11 / 365 | 11 فقط | 11 يومًا فقط | 11 only · Only 11 days |
| 100 / 365 | 100 يوم | 100 يوم | 100 days · 100 days |
| 101 / 2000 | 101 فقط | 101 يوم فقط | 101 only · Only 101 days |
| 3 / 7 | 3 أيام | 3 أيام | 3 days · 3 days |

## 4. Sheet sentences: who has more

For a difference of 0 the sheet shows the "nothing" sentence when both have none (first column) or the tie sentence when both have the same number (second column).

### Messages

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | — | تعادل تام: العدد نفسه لكل منكما. |
| 1 | أرسل علي رسائل أكثر من سارة، بفارق رسالة واحدة. | أرسلت سارة رسائل أكثر من علي، بفارق رسالة واحدة. |
| 2 | أرسل علي رسائل أكثر من سارة، بفارق رسالتين. | أرسلت سارة رسائل أكثر من علي، بفارق رسالتين. |
| 3 | أرسل علي رسائل أكثر من سارة، بفارق ثلاث رسائل. | أرسلت سارة رسائل أكثر من علي، بفارق ثلاث رسائل. |
| 11 | أرسل علي رسائل أكثر من سارة، بفارق إحدى عشرة رسالة. | أرسلت سارة رسائل أكثر من علي، بفارق إحدى عشرة رسالة. |
| 100 | أرسل علي رسائل أكثر من سارة، بفارق مئة رسالة. | أرسلت سارة رسائل أكثر من علي، بفارق مئة رسالة. |
| 101 | أرسل علي رسائل أكثر من سارة، بفارق 101 رسالة. | أرسلت سارة رسائل أكثر من علي، بفارق 101 رسالة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | — | A perfect tie: the same number for each of you. |
| 1 | Ali sent 1 more message than Sara. | Sara sent 1 more message than Ali. |
| 2 | Ali sent 2 more messages than Sara. | Sara sent 2 more messages than Ali. |
| 3 | Ali sent 3 more messages than Sara. | Sara sent 3 more messages than Ali. |
| 11 | Ali sent 11 more messages than Sara. | Sara sent 11 more messages than Ali. |
| 100 | Ali sent 100 more messages than Sara. | Sara sent 100 more messages than Ali. |
| 101 | Ali sent 101 more messages than Sara. | Sara sent 101 more messages than Ali. |

### Photos and stickers (typed WhatsApp card)

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لا صور ولا ستيكرز في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | أرسل علي صورًا وستيكرز أكثر من سارة، بفارق مرة واحدة. | أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق مرة واحدة. |
| 2 | أرسل علي صورًا وستيكرز أكثر من سارة، بفارق مرتين. | أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق مرتين. |
| 3 | أرسل علي صورًا وستيكرز أكثر من سارة، بفارق ثلاث مرات. | أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق ثلاث مرات. |
| 11 | أرسل علي صورًا وستيكرز أكثر من سارة، بفارق إحدى عشرة مرة. | أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق إحدى عشرة مرة. |
| 100 | أرسل علي صورًا وستيكرز أكثر من سارة، بفارق مئة مرة. | أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق مئة مرة. |
| 101 | أرسل علي صورًا وستيكرز أكثر من سارة، بفارق 101 مرة. | أرسلت سارة صورًا وستيكرز أكثر من علي، بفارق 101 مرة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | No photos or stickers in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali sent photos and stickers 1 more time than Sara. | Sara sent photos and stickers 1 more time than Ali. |
| 2 | Ali sent photos and stickers 2 more times than Sara. | Sara sent photos and stickers 2 more times than Ali. |
| 3 | Ali sent photos and stickers 3 more times than Sara. | Sara sent photos and stickers 3 more times than Ali. |
| 11 | Ali sent photos and stickers 11 more times than Sara. | Sara sent photos and stickers 11 more times than Ali. |
| 100 | Ali sent photos and stickers 100 more times than Sara. | Sara sent photos and stickers 100 more times than Ali. |
| 101 | Ali sent photos and stickers 101 more times than Sara. | Sara sent photos and stickers 101 more times than Ali. |

### Media (untyped WhatsApp card)

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لا وسائط في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | أرسل علي وسائط أكثر من سارة، بفارق مرة واحدة. | أرسلت سارة وسائط أكثر من علي، بفارق مرة واحدة. |
| 2 | أرسل علي وسائط أكثر من سارة، بفارق مرتين. | أرسلت سارة وسائط أكثر من علي، بفارق مرتين. |
| 3 | أرسل علي وسائط أكثر من سارة، بفارق ثلاث مرات. | أرسلت سارة وسائط أكثر من علي، بفارق ثلاث مرات. |
| 11 | أرسل علي وسائط أكثر من سارة، بفارق إحدى عشرة مرة. | أرسلت سارة وسائط أكثر من علي، بفارق إحدى عشرة مرة. |
| 100 | أرسل علي وسائط أكثر من سارة، بفارق مئة مرة. | أرسلت سارة وسائط أكثر من علي، بفارق مئة مرة. |
| 101 | أرسل علي وسائط أكثر من سارة، بفارق 101 مرة. | أرسلت سارة وسائط أكثر من علي، بفارق 101 مرة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | No media in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali sent media 1 more time than Sara. | Sara sent media 1 more time than Ali. |
| 2 | Ali sent media 2 more times than Sara. | Sara sent media 2 more times than Ali. |
| 3 | Ali sent media 3 more times than Sara. | Sara sent media 3 more times than Ali. |
| 11 | Ali sent media 11 more times than Sara. | Sara sent media 11 more times than Ali. |
| 100 | Ali sent media 100 more times than Sara. | Sara sent media 100 more times than Ali. |
| 101 | Ali sent media 101 more times than Sara. | Sara sent media 101 more times than Ali. |

### Reels (Instagram card)

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لا ريلز في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | أرسل علي ريلز أكثر من سارة، بفارق مقطع واحد. | أرسلت سارة ريلز أكثر من علي، بفارق مقطع واحد. |
| 2 | أرسل علي ريلز أكثر من سارة، بفارق مقطعين. | أرسلت سارة ريلز أكثر من علي، بفارق مقطعين. |
| 3 | أرسل علي ريلز أكثر من سارة، بفارق ثلاثة مقاطع. | أرسلت سارة ريلز أكثر من علي، بفارق ثلاثة مقاطع. |
| 11 | أرسل علي ريلز أكثر من سارة، بفارق أحد عشر مقطعًا. | أرسلت سارة ريلز أكثر من علي، بفارق أحد عشر مقطعًا. |
| 100 | أرسل علي ريلز أكثر من سارة، بفارق مئة مقطع. | أرسلت سارة ريلز أكثر من علي، بفارق مئة مقطع. |
| 101 | أرسل علي ريلز أكثر من سارة، بفارق 101 مقطع. | أرسلت سارة ريلز أكثر من علي، بفارق 101 مقطع. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | No reels in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali sent 1 more reel than Sara. | Sara sent 1 more reel than Ali. |
| 2 | Ali sent 2 more reels than Sara. | Sara sent 2 more reels than Ali. |
| 3 | Ali sent 3 more reels than Sara. | Sara sent 3 more reels than Ali. |
| 11 | Ali sent 11 more reels than Sara. | Sara sent 11 more reels than Ali. |
| 100 | Ali sent 100 more reels than Sara. | Sara sent 100 more reels than Ali. |
| 101 | Ali sent 101 more reels than Sara. | Sara sent 101 more reels than Ali. |

### Laughs

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لا ضحكات في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | ضحك علي أكثر من سارة، بفارق مرة واحدة. | ضحكت سارة أكثر من علي، بفارق مرة واحدة. |
| 2 | ضحك علي أكثر من سارة، بفارق مرتين. | ضحكت سارة أكثر من علي، بفارق مرتين. |
| 3 | ضحك علي أكثر من سارة، بفارق ثلاث مرات. | ضحكت سارة أكثر من علي، بفارق ثلاث مرات. |
| 11 | ضحك علي أكثر من سارة، بفارق إحدى عشرة مرة. | ضحكت سارة أكثر من علي، بفارق إحدى عشرة مرة. |
| 100 | ضحك علي أكثر من سارة، بفارق مئة مرة. | ضحكت سارة أكثر من علي، بفارق مئة مرة. |
| 101 | ضحك علي أكثر من سارة، بفارق 101 مرة. | ضحكت سارة أكثر من علي، بفارق 101 مرة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | No laughs in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali laughed 1 more time than Sara. | Sara laughed 1 more time than Ali. |
| 2 | Ali laughed 2 more times than Sara. | Sara laughed 2 more times than Ali. |
| 3 | Ali laughed 3 more times than Sara. | Sara laughed 3 more times than Ali. |
| 11 | Ali laughed 11 more times than Sara. | Sara laughed 11 more times than Ali. |
| 100 | Ali laughed 100 more times than Sara. | Sara laughed 100 more times than Ali. |
| 101 | Ali laughed 101 more times than Sara. | Sara laughed 101 more times than Ali. |

### Voice messages

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لا رسائل صوتية في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | أرسل علي رسائل صوتية أكثر من سارة، بفارق رسالة واحدة. | أرسلت سارة رسائل صوتية أكثر من علي، بفارق رسالة واحدة. |
| 2 | أرسل علي رسائل صوتية أكثر من سارة، بفارق رسالتين. | أرسلت سارة رسائل صوتية أكثر من علي، بفارق رسالتين. |
| 3 | أرسل علي رسائل صوتية أكثر من سارة، بفارق ثلاث رسائل. | أرسلت سارة رسائل صوتية أكثر من علي، بفارق ثلاث رسائل. |
| 11 | أرسل علي رسائل صوتية أكثر من سارة، بفارق إحدى عشرة رسالة. | أرسلت سارة رسائل صوتية أكثر من علي، بفارق إحدى عشرة رسالة. |
| 100 | أرسل علي رسائل صوتية أكثر من سارة، بفارق مئة رسالة. | أرسلت سارة رسائل صوتية أكثر من علي، بفارق مئة رسالة. |
| 101 | أرسل علي رسائل صوتية أكثر من سارة، بفارق 101 رسالة. | أرسلت سارة رسائل صوتية أكثر من علي، بفارق 101 رسالة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | No voice messages in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali sent 1 more voice message than Sara. | Sara sent 1 more voice message than Ali. |
| 2 | Ali sent 2 more voice messages than Sara. | Sara sent 2 more voice messages than Ali. |
| 3 | Ali sent 3 more voice messages than Sara. | Sara sent 3 more voice messages than Ali. |
| 11 | Ali sent 11 more voice messages than Sara. | Sara sent 11 more voice messages than Ali. |
| 100 | Ali sent 100 more voice messages than Sara. | Sara sent 100 more voice messages than Ali. |
| 101 | Ali sent 101 more voice messages than Sara. | Sara sent 101 more voice messages than Ali. |

### Who starts the conversation

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لا بدايات جديدة في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | بدأ علي المحادثة أكثر من سارة، بفارق مرة واحدة. | بدأت سارة المحادثة أكثر من علي، بفارق مرة واحدة. |
| 2 | بدأ علي المحادثة أكثر من سارة، بفارق مرتين. | بدأت سارة المحادثة أكثر من علي، بفارق مرتين. |
| 3 | بدأ علي المحادثة أكثر من سارة، بفارق ثلاث مرات. | بدأت سارة المحادثة أكثر من علي، بفارق ثلاث مرات. |
| 11 | بدأ علي المحادثة أكثر من سارة، بفارق إحدى عشرة مرة. | بدأت سارة المحادثة أكثر من علي، بفارق إحدى عشرة مرة. |
| 100 | بدأ علي المحادثة أكثر من سارة، بفارق مئة مرة. | بدأت سارة المحادثة أكثر من علي، بفارق مئة مرة. |
| 101 | بدأ علي المحادثة أكثر من سارة، بفارق 101 مرة. | بدأت سارة المحادثة أكثر من علي، بفارق 101 مرة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | No new conversation started in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali started the conversation 1 more time than Sara. | Sara started the conversation 1 more time than Ali. |
| 2 | Ali started the conversation 2 more times than Sara. | Sara started the conversation 2 more times than Ali. |
| 3 | Ali started the conversation 3 more times than Sara. | Sara started the conversation 3 more times than Ali. |
| 11 | Ali started the conversation 11 more times than Sara. | Sara started the conversation 11 more times than Ali. |
| 100 | Ali started the conversation 100 more times than Sara. | Sara started the conversation 100 more times than Ali. |
| 101 | Ali started the conversation 101 more times than Sara. | Sara started the conversation 101 more times than Ali. |

### Custom word

| الفارق | هو (علي يتقدّم) | هي (سارة تتقدّم) |
|---|---|---|
| 0 | لم يكتب أحد «صباح الخير» في هذه الفترة. | تعادل تام: العدد نفسه لكل منكما. |
| 1 | كتب علي «صباح الخير» أكثر من سارة، بفارق مرة واحدة. | كتبت سارة «صباح الخير» أكثر من علي، بفارق مرة واحدة. |
| 2 | كتب علي «صباح الخير» أكثر من سارة، بفارق مرتين. | كتبت سارة «صباح الخير» أكثر من علي، بفارق مرتين. |
| 3 | كتب علي «صباح الخير» أكثر من سارة، بفارق ثلاث مرات. | كتبت سارة «صباح الخير» أكثر من علي، بفارق ثلاث مرات. |
| 11 | كتب علي «صباح الخير» أكثر من سارة، بفارق إحدى عشرة مرة. | كتبت سارة «صباح الخير» أكثر من علي، بفارق إحدى عشرة مرة. |
| 100 | كتب علي «صباح الخير» أكثر من سارة، بفارق مئة مرة. | كتبت سارة «صباح الخير» أكثر من علي، بفارق مئة مرة. |
| 101 | كتب علي «صباح الخير» أكثر من سارة، بفارق 101 مرة. | كتبت سارة «صباح الخير» أكثر من علي، بفارق 101 مرة. |

| Difference | He (Ali leads) | She (Sara leads) |
|---|---|---|
| 0 | Nobody wrote “good morning” in this period. | A perfect tie: the same number for each of you. |
| 1 | Ali wrote “good morning” 1 more time than Sara. | Sara wrote “good morning” 1 more time than Ali. |
| 2 | Ali wrote “good morning” 2 more times than Sara. | Sara wrote “good morning” 2 more times than Ali. |
| 3 | Ali wrote “good morning” 3 more times than Sara. | Sara wrote “good morning” 3 more times than Ali. |
| 11 | Ali wrote “good morning” 11 more times than Sara. | Sara wrote “good morning” 11 more times than Ali. |
| 100 | Ali wrote “good morning” 100 more times than Sara. | Sara wrote “good morning” 100 more times than Ali. |
| 101 | Ali wrote “good morning” 101 more times than Sara. | Sara wrote “good morning” 101 more times than Ali. |

## 5. Sheet titles and headlines

| العربية | English |
|---|---|
| الرسائل | Messages |
| الصور والستيكرز | Photos and stickers |
| الوسائط | Media |
| الريلز | Reels |
| أطول سلسلة يومية | Longest daily streak |
| الضحكات | Laughs |
| الرسائل الصوتية | Voice messages |
| أكثر يوم نشاطًا | Most active day |
| من يبدأ المحادثة | Who starts the conversation |
| أيام الانقطاع | Days without messages |
| كلمتكم «صباح الخير» | Your word “good morning” |
| من يرد أسرع | Who replies faster |

### Headlines that name a person

|  | هو | هي | تعادل | English |
|---|---|---|---|---|
| من يبدأ | علي يبدأ أكثر | سارة تبدأ أكثر | تعادل | Ali starts more / It's a tie |
| من يرد أسرع | علي يرد أسرع | سارة ترد أسرع | تعادل | Sara replies faster / It's a tie |

### Media headlines

| n | صور وستيكرز | وسائط | ريلز | English |
|---|---|---|---|---|
| 0 | ولا صورة ولا ستيكر | ولا مرة | ولا ريلز | 0 photos and stickers / 0 times / 0 reels |
| 1 | صورة أو ستيكر واحد | مرة واحدة | ريلز واحد | 1 photo or sticker / 1 time / 1 reel |
| 2 | صورتان أو ستيكران | مرتان | مقطعا ريلز | 2 photos and stickers / 2 times / 2 reels |
| 3 | 3 صور وستيكرز | 3 مرات | 3 ريلز | 3 photos and stickers / 3 times / 3 reels |
| 11 | 11 صورة وستيكر | 11 مرة | 11 ريلز | 11 photos and stickers / 11 times / 11 reels |
| 100 | 100 صورة وستيكر | 100 مرة | 100 ريلز | 100 photos and stickers / 100 times / 100 reels |
| 101 | 101 صورة وستيكر | 101 مرة | 101 ريلز | 101 photos and stickers / 101 times / 101 reels |

## 6. Other sheet sentences

### Replies: the lines under each person's bar

|  | هو | هي | English |
|---|---|---|---|
| usual: 0 underMinute | وقت رده المعتاد أثناء المحادثة: أقل من دقيقة | وقت ردها المعتاد أثناء المحادثة: أقل من دقيقة | Usual reply while chatting: under a minute |
| usual: 1 minute | وقت رده المعتاد أثناء المحادثة: دقيقة واحدة | وقت ردها المعتاد أثناء المحادثة: دقيقة واحدة | Usual reply while chatting: 1 minute |
| usual: 2 minute | وقت رده المعتاد أثناء المحادثة: دقيقتان | وقت ردها المعتاد أثناء المحادثة: دقيقتان | Usual reply while chatting: 2 minutes |
| usual: 3 minute | وقت رده المعتاد أثناء المحادثة: 3 دقائق | وقت ردها المعتاد أثناء المحادثة: 3 دقائق | Usual reply while chatting: 3 minutes |
| usual: 11 minute | وقت رده المعتاد أثناء المحادثة: 11 دقيقة | وقت ردها المعتاد أثناء المحادثة: 11 دقيقة | Usual reply while chatting: 11 minutes |
| usual: 1 hour | وقت رده المعتاد أثناء المحادثة: ساعة واحدة | وقت ردها المعتاد أثناء المحادثة: ساعة واحدة | Usual reply while chatting: 1 hour |
| usual: 3 hour | وقت رده المعتاد أثناء المحادثة: 3 ساعات | وقت ردها المعتاد أثناء المحادثة: 3 ساعات | Usual reply while chatting: 3 hours |
| longest: 0 underMinute | أطول انتظار قبل رد علي: أقل من دقيقة، بدأ في 12 مارس | أطول انتظار قبل رد سارة: أقل من دقيقة، بدأ في 12 مارس 2026 | Longest wait before Sara replied: under a minute, from 12 March |
| longest: 2 minute | أطول انتظار قبل رد علي: دقيقتان، بدأ في 12 مارس | أطول انتظار قبل رد سارة: دقيقتان، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 2 minutes, from 12 March |
| longest: 1 hour | أطول انتظار قبل رد علي: ساعة واحدة، بدأ في 12 مارس | أطول انتظار قبل رد سارة: ساعة واحدة، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 1 hour, from 12 March |
| longest: 25 hour | أطول انتظار قبل رد علي: 25 ساعة، بدأ في 12 مارس | أطول انتظار قبل رد سارة: 25 ساعة، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 25 hours, from 12 March |
| longest: 2 day | أطول انتظار قبل رد علي: يومان، بدأ في 12 مارس | أطول انتظار قبل رد سارة: يومان، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 2 days, from 12 March |
| longest: 3 day | أطول انتظار قبل رد علي: 3 أيام، بدأ في 12 مارس | أطول انتظار قبل رد سارة: 3 أيام، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 3 days, from 12 March |
| longest: 11 day | أطول انتظار قبل رد علي: 11 يومًا، بدأ في 12 مارس | أطول انتظار قبل رد سارة: 11 يومًا، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 11 days, from 12 March |
| longest: 14 day | أطول انتظار قبل رد علي: 14 يومًا، بدأ في 12 مارس | أطول انتظار قبل رد سارة: 14 يومًا، بدأ في 12 مارس 2026 | Longest wait before Sara replied: 14 days, from 12 March |

### Replies: close shares, decided by waits over 24 hours

| العربية | English |
|---|---|
| النسبتان متقاربتان جدًا، فحُسمت بعدد الردود بعد أكثر من 24 ساعة: سارة 0، علي 1. | Your shares are very close. Replies after more than 24 hours decide it: Sara 0, Ali 1. |
| النسبتان متقاربتان جدًا، فحُسمت بعدد الردود بعد أكثر من 24 ساعة: سارة 0، علي 14. | Your shares are very close. Replies after more than 24 hours decide it: Sara 0, Ali 14. |
| النسبتان متقاربتان جدًا، فحُسمت بعدد الردود بعد أكثر من 24 ساعة: سارة 3، علي 101. | Your shares are very close. Replies after more than 24 hours decide it: Sara 3, Ali 101. |

### Most active day

| n | العربية | English |
|---|---|---|
| 1 | وصلتم إلى رسالة واحدة في يوم واحد! | You reached 1 message in a single day! |
| 2 | وصلتم إلى رسالتين في يوم واحد! | You reached 2 messages in a single day! |
| 3 | وصلتم إلى ثلاث رسائل في يوم واحد! | You reached 3 messages in a single day! |
| 11 | وصلتم إلى إحدى عشرة رسالة في يوم واحد! | You reached 11 messages in a single day! |
| 100 | وصلتم إلى مئة رسالة في يوم واحد! | You reached 100 messages in a single day! |
| 101 | وصلتم إلى 101 رسالة في يوم واحد! | You reached 101 messages in a single day! |
| 612 | وصلتم إلى 612 رسالة في يوم واحد! | You reached 612 messages in a single day! |

### Longest streak

| الأيام | العربية | English |
|---|---|---|
| 47 | من 3 مارس إلى 18 أبريل، بلا يوم واحد من الصمت. | From 3 March to 18 April, without a single silent day. |
| 47 (chat longer than a year) | من 20 ديسمبر 2025 إلى 4 فبراير 2026، بلا يوم واحد من الصمت. | From 20 December 2025 to 4 February 2026, without a single silent day. |
| 1 | يوم واحد فقط: 3 مارس. | Just one day: 3 March. |

### Fixed sentences

| العربية | English |
|---|---|
| تعادل تام: العدد نفسه لكل منكما. | A perfect tie: the same number for each of you. |
| تعادل: نسبة الردود خلال ساعة متقاربة جدًا بينكما. | A tie: your shares of replies within an hour are very close. |
| لم يمرّ يوم واحد بلا رسائل. | Not a single day went by without messages. |
| نحسب نسبة الردود التي وصلت خلال ساعة من أول رسالة بقيت بلا رد. بداية محادثة جديدة لا تُعدّ ردًا. | We count the share of replies that came within an hour of the first message left without an answer. Starting a new conversation is not a reply. |
| ملف أندرويد بدون وسائط لا يفرّق بين الصور والستيكرز والفيديو والصوت، فجمعناها كلها هنا. | An Android export without media does not tell photos, stickers, videos and voice notes apart, so we counted them all together here. |
| و12 أخرى | and 12 more |

## 7. Dates and ranges

|  | العربية | English |
|---|---|---|
| Day | 14 فبراير | 14 February |
| Day with year | 14 فبراير 2026 | 14 February 2026 |
| One silent day | 12 يونيو | 12 June |
| Two days | 12–13 يونيو (يومان) | 12–13 June (2 days) |
| Range in one month | 3–9 مارس (7 أيام) | 3–9 March (7 days) |
| Range across months | 20 فبراير – 2 مارس (11 يومًا) | 20 February – 2 March (11 days) |
| Range across years | 30 ديسمبر 2025 – 2 يناير 2026 (4 أيام) | 30 December 2025 – 2 January 2026 (4 days) |

All twelve months: يناير، فبراير، مارس، أبريل، مايو، يونيو، يوليو، أغسطس، سبتمبر، أكتوبر، نوفمبر، ديسمبر.
