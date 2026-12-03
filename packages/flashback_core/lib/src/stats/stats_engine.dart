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

/// A pause at least this long can start a new conversation (plan 8.2, Q6),
/// unless the message answers the other person: see [analyze]. A reply faster
/// than this counts as given "while chatting".
const double conversationGapMs = 6 * 60 * 60 * 1000.0;

/// Computes every stat of [period] from a parsed chat (docs/plan.md, section 8).
///
/// [customWord] is the word as the user typed it; pass it only after the word
/// pass has filled the table's word hits.
///
/// Who starts: the first message of the window; a message after a gap of six
/// hours or more when the same person also wrote the previous one; and any
/// message after a gap of more than 14 days. After a shorter gap, a message
/// that follows the OTHER person's is a late reply, not a start.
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
  final replies = [0, 0];
  final withinHour = [0, 0];
  final chattingWaits = [<double>[], <double>[]];
  final longestWait = [-1.0, -1.0];
  final longestFrom = [0.0, 0.0];
  var untypedMedia = 0;

  const photo = MessageKind.photo, sticker = MessageKind.sticker;
  var hasPrev = false;
  var prevT = 0.0;
  var prevSender = -1;
  var windowHasMessage = false;

  for (var i = 0; i < n; i++) {
    if (countable[i] == 0) continue;
    final t = table.timeAt(i);
    final s = table.senderAt(i);
    final day = dayIndexOf(t);
    final inWindow = window.contains(day);

    // Conversation starts and replies look at the previous countable message,
    // even when it lies before the window.
    final gap = hasPrev ? t - prevT : double.infinity;
    final isReply = hasPrev && prevSender != s && gap <= maxReplyWaitMs;
    if (inWindow) {
      if (!windowHasMessage || (gap >= conversationGapMs && !isReply)) {
        starts[s]++;
      }
      windowHasMessage = true;
      if (isReply) {
        // A reply stamped before the message it answers is an instant one.
        final wait = gap < 0 ? 0.0 : gap;
        replies[s]++;
        if (wait <= replyWithinMs) withinHour[s]++;
        if (wait < conversationGapMs) chattingWaits[s].add(wait / 1000);
        if (wait >= longestWait[s]) {
          longestWait[s] = wait;
          longestFrom[s] = prevT;
        }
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

  // Fastest replier: the share of replies within an hour.
  final enough = replies[0] >= minRepliesForFastest &&
      replies[1] >= minRepliesForFastest;
  final tie = enough &&
      isReplyTie(
        withinA: withinHour[0],
        repliesA: replies[0],
        withinB: withinHour[1],
        repliesB: replies[1],
      );
  // Not a tie: the shares differ, so comparing them is exact.
  final firstLeads =
      withinHour[0] * replies[1] > withinHour[1] * replies[0];

  ReplierSide side(int s) {
    if (replies[s] == 0) return const ReplierSide.none();
    final usual =
        chattingWaits[s].isEmpty ? null : medianSeconds(chattingWaits[s]);
    return ReplierSide(
      replies: replies[s],
      withinHour: withinHour[s],
      percent: sharePercent(withinHour[s], replies[s]),
      usualSeconds: usual,
      usual: usual == null ? null : WithinTime.ofSeconds(usual),
      longestSeconds: longestWait[s] / 1000,
      longest: WithinTime.ofWait(longestWait[s] / 1000),
      longestFrom: isoDate(dayIndexOf(longestFrom[s])),
    );
  }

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
      perSender: [side(0), side(1)],
      winner: enough && !tie ? (firstLeads ? 0 : 1) : null,
      tie: tie,
      sharedPercent: enough
          ? sharePercent(
              withinHour[0] + withinHour[1], replies[0] + replies[1])
          : null,
    ),
  );
}
