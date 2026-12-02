import 'dart:typed_data';

import '../model/analysis_result.dart';
import '../model/chat_meta.dart';
import '../model/errors.dart';
import '../model/message_kind.dart';
import '../model/message_table.dart';
import '../model/period.dart';
import 'card_variant.dart';
import 'day_stats.dart';
import 'fastest_replier.dart';
import 'period_window.dart';

/// A message starts a conversation when the previous message is at least this
/// long ago (plan 8.2, Q6). The same gap separates a reply from a new
/// conversation.
const double conversationGapMs = 6 * 60 * 60 * 1000.0;

/// Computes every stat of [period] from a parsed chat (docs/plan.md, section 8).
///
/// [customWord] is the word as the user typed it; pass it only after the word
/// pass has filled the table's word hits.
///
/// Throws `emptyChat` when the table has no countable message.
AnalysisResult analyze(
  MessageTable table,
  ChatMeta meta, {
  required Period period,
  String? customWord,
}) {
  final n = table.length;
  final countable = Uint8List(n);
  final cTable = [
    for (final k in MessageKind.values) k.isCountable ? 1 : 0,
  ];
  final mediaTable = [
    for (final k in MessageKind.values) k.isMedia ? 1 : 0,
  ];

  // The chat's first and last day, over countable messages.
  var firstDay = 0, lastDay = 0, any = false;
  for (var i = 0; i < n; i++) {
    if (cTable[table.kindIndexAt(i)] == 0) continue;
    countable[i] = 1;
    final d = dayIndexOf(table.timeAt(i));
    if (!any) {
      any = true;
      firstDay = lastDay = d;
    } else {
      if (d < firstDay) firstDay = d;
      if (d > lastDay) lastDay = d;
    }
  }
  if (!any) throw const FlashbackException(FlashbackErrorCode.emptyChat);

  final window = PeriodWindow.of(period, firstDay, lastDay);
  final days = window.days;
  final perDay = Int32List(days);
  final perDaySender = [Int32List(days), Int32List(days)];

  final total = [0, 0];
  final photosStickers = [0, 0];
  final voice = [0, 0];
  final media = [0, 0];
  final reels = [0, 0];
  final laughs = [0, 0];
  final starts = [0, 0];
  final words = [0, 0];
  final replies = [<double>[], <double>[]];
  var untypedMedia = 0;

  const photo = MessageKind.photo, sticker = MessageKind.sticker;
  var hasPrev = false;
  var prevT = 0.0;
  var prevSender = -1;

  for (var i = 0; i < n; i++) {
    if (countable[i] == 0) continue;
    final t = table.timeAt(i);
    final s = table.senderAt(i);
    final day = dayIndexOf(t);
    final inWindow = window.contains(day);

    // Conversation starts and replies look at the previous countable message,
    // even when it lies before the window.
    final gap = hasPrev ? t - prevT : double.infinity;
    final isStart = gap >= conversationGapMs;
    if (inWindow) {
      if (isStart) {
        starts[s]++;
      } else if (prevSender != s) {
        replies[s].add((gap < 0 ? 0 : gap) / 1000);
      }

      total[s]++;
      final off = day - window.startDay;
      perDay[off]++;
      perDaySender[s][off]++;

      final kind = table.kindAt(i);
      if (mediaTable[kind.index] != 0) {
        media[s]++;
        if (kind == MessageKind.mediaUnknown) untypedMedia++;
      }
      if (kind == photo || kind == sticker) {
        photosStickers[s]++;
      } else if (kind == MessageKind.voice) {
        voice[s]++;
      } else if (kind == MessageKind.reel) {
        reels[s]++;
      }
      if (table.hasLaugh(i)) laughs[s]++;
      words[s] += table.wordHitsAt(i);
    }
    hasPrev = true;
    prevT = t;
    prevSender = s;
  }

  final isWhatsApp = meta.source == ChatSource.whatsapp;
  final variant = isWhatsApp
      ? whatsAppCardVariant(
          mediaMessages: media[0] + media[1], untypedMedia: untypedMedia)
      : CardVariant.instagram;
  final typed = variant != CardVariant.untyped;

  SplitStat split(List<int> v, {bool available = true}) => SplitStat(
        available: available,
        total: v[0] + v[1],
        perSender: List.unmodifiable(v),
      );

  // Day-based stats.
  final streak = longestStreak(perDay)!; // the anchor day always has a message
  final silent = silentRanges(perDay);
  var silentCount = 0;
  for (final r in silent) {
    silentCount += r.days;
  }
  final busiest = mostActiveDay(perDay);
  String date(int offset) => isoDate(window.startDay + offset);

  // Fastest replier.
  final medians = [medianSeconds(replies[0]), medianSeconds(replies[1])];
  final enough = replies[0].length >= minRepliesForFastest &&
      replies[1].length >= minRepliesForFastest;
  final tie = enough &&
      isReplyTie(
        medians[0],
        medians[1],
        minutePrecision: meta.minutePrecision,
      );
  final sides = [
    for (var s = 0; s < 2; s++)
      () {
        if (replies[s].isEmpty) {
          return const ReplierSide(
              replies: 0,
              medianSeconds: null,
              withinValue: null,
              withinUnit: null);
        }
        final w = WithinTime.ofSeconds(medians[s]);
        return ReplierSide(
          replies: replies[s].length,
          medianSeconds: medians[s],
          withinValue: w.value,
          withinUnit: w.unit,
        );
      }(),
  ];

  return AnalysisResult(
    source: meta.source,
    participants: meta.participants,
    requestedPeriod: period,
    effectivePeriod: window.effective,
    startDate: isoDate(window.startDay),
    endDate: isoDate(window.endDay),
    days: days,
    cardVariant: variant,
    totalMessages: split(total),
    reels: split(reels, available: !isWhatsApp),
    photosAndStickers: split(photosStickers, available: isWhatsApp && typed),
    mediaShared: split(media),
    voice: split(voice, available: typed),
    laughs: split(laughs),
    conversationStarts: StartsStat(
      total: starts[0] + starts[1],
      perSender: List.unmodifiable(starts),
      leader: starts[0] == starts[1] ? null : (starts[0] > starts[1] ? 0 : 1),
    ),
    customWord: WordStat(
      available: customWord != null,
      word: customWord,
      total: customWord == null ? 0 : words[0] + words[1],
      perSender: customWord == null ? const [0, 0] : List.unmodifiable(words),
    ),
    streak: StreakStat(
      days: streak.days,
      startDate: date(streak.start),
      endDate: date(streak.end),
    ),
    silentDays: SilentDaysStat(
      count: silentCount,
      ranges: [
        for (final r in silent) SilentRange(date(r.start), date(r.end), r.days),
      ],
    ),
    mostActiveDay: MostActiveDayStat(
      date: date(busiest),
      total: perDay[busiest],
      perSender: [perDaySender[0][busiest], perDaySender[1][busiest]],
    ),
    fastestReplier: FastestReplierStat(
      available: enough,
      perSender: sides,
      winner: enough && !tie ? (medians[0] <= medians[1] ? 0 : 1) : null,
      tie: tie,
    ),
  );
}
