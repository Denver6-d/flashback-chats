// End to end on the verified fixtures: parse, word pass, analyze.
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  late Map<String, Uint8List> fx;

  setUpAll(() async {
    fx = await loadFixtures('whatsapp');
  });

  Future<AnalysisResult> run(String file, {String? word, Period? period}) async {
    final source = MemoryByteSource(fx[file]!);
    final chat = await parseWhatsAppChat(source, now: testNow);
    if (word != null) {
      await countWhatsAppWord(chat, source, CustomWordMatcher.tryCreate(word)!);
    }
    return analyze(chat.table, chat.meta,
        period: period ?? Period.wholeChat, customWord: word);
  }

  test('Android with media: the typed card', () async {
    final r = await run('android_ar_media.txt', word: 'هاي');
    expect(r.participants, ['Omar', 'سارة']);
    expect([r.startDate, r.endDate, r.days], ['2026-12-01', '2026-12-01', 1]);
    expect(r.effectivePeriod, Period.wholeChat);

    // 20 rows minus one deleted message and three blank rows.
    expect(r.totalMessages.total, 16);
    expect(r.totalMessages.perSender, [12, 4]);

    expect(r.cardVariant, CardVariant.typed);
    expect(r.photosAndStickers.available, isTrue);
    expect(r.photosAndStickers.total, 4, reason: '2 photos + 2 stickers');
    expect(r.photosAndStickers.perSender, [3, 1]);
    expect(r.voice.total, 1);
    expect(r.voice.perSender, [1, 0]);
    expect(r.mediaShared.total, 8,
        reason: '2 photos, 2 stickers, 1 voice, 1 document, 2 videos');

    // "Hi lol" (Sara), the 😂 message (Omar), "ههههههههه" (Sara).
    expect(r.laughs.total, 3);
    expect(r.laughs.perSender, [1, 2]);

    expect(r.conversationStarts.perSender, [1, 0]);
    expect(r.streak.days, 1);
    expect(r.silentDays.count, 0);
    expect(r.mostActiveDay.date, '2026-12-01');
    expect(r.mostActiveDay.total, 16);

    // «هاييي» and «هاييييي» both normalise to «هاي».
    expect(r.customWord.total, 2);
    expect(r.customWord.perSender, [2, 0]);

    expect(r.fastestReplier.available, isFalse,
        reason: 'four replies each, fewer than ten');
    expect(r.fastestReplier.perSender[0].replies, 4);
    expect(r.fastestReplier.perSender[1].replies, 4);
  });

  test('Android without media: the untyped card', () async {
    final r = await run('android_ar_nomedia.txt');
    expect(r.totalMessages.total, 16);
    expect(r.totalMessages.perSender, [12, 4]);
    expect(r.cardVariant, CardVariant.untyped);
    expect(r.photosAndStickers.available, isFalse);
    expect(r.voice.available, isFalse);
    expect(r.mediaShared.total, 8);
    expect(r.mediaShared.perSender, [6, 2]);
    expect(r.mostActiveDay.total, 16);
    expect(r.laughs.perSender, [1, 2]);
  });

  test('English Android exports give the same numbers plus row 21', () async {
    final media = await run('android_en_media.txt');
    expect(media.totalMessages.perSender, [12, 5]);
    expect(media.cardVariant, CardVariant.typed);
    expect(media.mediaShared.total, 9, reason: 'one more document');
    expect(media.photosAndStickers.total, 4);
    expect(media.laughs.perSender, [1, 2]);

    final noMedia = await run('android_en_nomedia.txt');
    expect(noMedia.totalMessages.perSender, [12, 5]);
    expect(noMedia.cardVariant, CardVariant.untyped);
    expect(noMedia.mediaShared.total, 9);
  });

  test('iPhone: typed even without media', () async {
    final r = await run('ios_ar_nomedia.txt', word: 'lol');
    // 21 rows minus one deleted message and two calls.
    expect(r.totalMessages.total, 18);
    expect(r.totalMessages.perSender, [14, 4]);
    expect(r.cardVariant, CardVariant.typed);
    expect(r.photosAndStickers.total, 5, reason: '3 photos + 2 stickers');
    expect(r.photosAndStickers.perSender, [4, 1]);
    expect(r.voice.total, 1);
    expect(r.mediaShared.total, 9,
        reason: '3 photos, 2 stickers, 1 voice, 1 document, 1 video, 1 GIF');
    expect(r.laughs.perSender, [1, 2]);
    expect(r.customWord.perSender, [0, 1]);
  });

  test('captions are searched: the word in a caption counts with media only',
      () async {
    final media = await run('android_ar_media.txt', word: 'فديتني');
    expect(media.customWord.perSender, [1, 0]);
    final noMedia = await run('android_ar_nomedia.txt', word: 'فديتني');
    expect(noMedia.customWord.total, 0,
        reason: 'the caption is lost in an export without media');
    final ios = await run('ios_ar_nomedia.txt', word: 'تركي');
    expect(ios.customWord.perSender, [1, 0]);
  });

  test('placeholders and file names are never searched', () async {
    // «الصورة» appears only inside the iPhone photo placeholder,
    // "gymbro" only in a document file name.
    expect((await run('ios_ar_nomedia.txt', word: 'الصورة')).customWord.total, 0);
    expect((await run('ios_ar_nomedia.txt', word: 'gymbro')).customWord.total, 0);
    expect((await run('android_en_media.txt', word: 'attached')).customWord.total,
        0);
    expect((await run('android_en_nomedia.txt', word: 'omitted')).customWord.total,
        0);
  });

  test('counting a second word replaces the first', () async {
    final source = MemoryByteSource(fx['android_ar_media.txt']!);
    final chat = await parseWhatsAppChat(source, now: testNow);
    await countWhatsAppWord(chat, source, CustomWordMatcher.tryCreate('هاي')!);
    await countWhatsAppWord(chat, source, CustomWordMatcher.tryCreate('lol')!);
    final r = analyze(chat.table, chat.meta,
        period: Period.wholeChat, customWord: 'lol');
    expect(r.customWord.perSender, [0, 1]);
  });

  test('every period of a one-day chat is the whole chat', () async {
    for (final p in Period.values) {
      final r = await run('android_ar_media.txt', period: p);
      expect(r.requestedPeriod, p);
      expect(r.effectivePeriod, Period.wholeChat);
      expect(r.totalMessages.total, 16);
    }
  });

  test('laugh flags on the parsed table', () async {
    final chat = await parseWhatsAppChat(
        MemoryByteSource(fx['android_ar_media.txt']!),
        now: testNow);
    final laughRows = [
      for (var i = 0; i < chat.table.length; i++)
        if (chat.table.hasLaugh(i)) i + 1
    ];
    expect(laughRows, [2, 3, 10]);
  });
}
