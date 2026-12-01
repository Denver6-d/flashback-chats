import '../stats/card_variant.dart';
import 'message_kind.dart';
import 'period.dart';

/// A count with its per-person split. `perSender[i]` belongs to
/// `participants[i]`.
class SplitStat {
  const SplitStat({
    required this.available,
    required this.total,
    required this.perSender,
  });

  const SplitStat.unavailable()
      : available = false,
        total = 0,
        perSender = const [0, 0];

  /// False when this export cannot support the stat (for example voice
  /// messages in a WhatsApp export without media types).
  final bool available;
  final int total;
  final List<int> perSender;

  Map<String, Object?> toJson() =>
      {'available': available, 'total': total, 'perSender': perSender};
}

/// Who starts conversations: a first message after a gap of six hours or more.
class StartsStat {
  const StartsStat({
    required this.total,
    required this.perSender,
    required this.leader,
  });

  final int total;
  final List<int> perSender;

  /// Index of the person who starts more often; null on a tie.
  final int? leader;

  Map<String, Object?> toJson() => {
        'available': true,
        'total': total,
        'perSender': perSender,
        'leader': leader,
      };
}

/// The user-chosen word, counted per person.
class WordStat {
  const WordStat({
    required this.available,
    required this.word,
    required this.total,
    required this.perSender,
  });

  final bool available;
  final String? word;
  final int total;
  final List<int> perSender;

  Map<String, Object?> toJson() => {
        'available': available,
        'word': word,
        'total': total,
        'perSender': perSender,
      };
}

/// Longest run of consecutive days with at least one message.
class StreakStat {
  const StreakStat({
    required this.days,
    required this.startDate,
    required this.endDate,
  });

  final int days;
  final String startDate;
  final String endDate;

  Map<String, Object?> toJson() => {
        'available': true,
        'days': days,
        'startDate': startDate,
        'endDate': endDate,
      };
}

/// A run of days without any message.
class SilentRange {
  const SilentRange(this.startDate, this.endDate, this.days);
  final String startDate;
  final String endDate;
  final int days;

  Map<String, Object?> toJson() =>
      {'startDate': startDate, 'endDate': endDate, 'days': days};
}

/// Days in the window with no messages, grouped into ranges.
class SilentDaysStat {
  const SilentDaysStat({required this.count, required this.ranges});
  final int count;
  final List<SilentRange> ranges;

  Map<String, Object?> toJson() => {
        'available': true,
        'count': count,
        'ranges': [for (final r in ranges) r.toJson()],
      };
}

/// The day with the most messages.
class MostActiveDayStat {
  const MostActiveDayStat({
    required this.date,
    required this.total,
    required this.perSender,
  });

  final String date;
  final int total;
  final List<int> perSender;

  Map<String, Object?> toJson() => {
        'available': true,
        'date': date,
        'total': total,
        'perSender': perSender,
      };
}

/// One person's reply speed.
class ReplierSide {
  const ReplierSide({
    required this.replies,
    required this.medianSeconds,
    required this.withinValue,
    required this.withinUnit,
  });

  final int replies;

  /// Null when this person has no replies in the window.
  final double? medianSeconds;

  /// "Usually within [withinValue] [withinUnit]"; unit is "minute" or "hour".
  final int? withinValue;
  final String? withinUnit;

  Map<String, Object?> toJson() => {
        'replies': replies,
        'medianSeconds': medianSeconds,
        'withinValue': withinValue,
        'withinUnit': withinUnit,
      };
}

/// Fastest replier. When [available] is false the card hides the strip.
class FastestReplierStat {
  const FastestReplierStat({
    required this.available,
    required this.perSender,
    required this.winner,
    required this.tie,
  });

  /// Both people have at least ten replies in the window.
  final bool available;
  final List<ReplierSide> perSender;

  /// Index of the faster person; null on a tie or when unavailable.
  final int? winner;
  final bool tie;

  Map<String, Object?> toJson() => {
        'available': available,
        'perSender': [for (final s in perSender) s.toJson()],
        'winner': winner,
        'tie': tie,
      };
}

/// Everything the result card and its sheets need, as plain data.
class AnalysisResult {
  const AnalysisResult({
    required this.source,
    required this.participants,
    required this.requestedPeriod,
    required this.effectivePeriod,
    required this.startDate,
    required this.endDate,
    required this.days,
    required this.cardVariant,
    required this.totalMessages,
    required this.reels,
    required this.photosAndStickers,
    required this.mediaShared,
    required this.voice,
    required this.laughs,
    required this.conversationStarts,
    required this.customWord,
    required this.streak,
    required this.silentDays,
    required this.mostActiveDay,
    required this.fastestReplier,
  });

  final ChatSource source;
  final List<String> participants;
  final Period requestedPeriod;

  /// [Period.wholeChat] when the chat is shorter than the requested window.
  final Period effectivePeriod;
  final String startDate;
  final String endDate;
  final int days;
  final CardVariant cardVariant;

  final SplitStat totalMessages;
  final SplitStat reels;
  final SplitStat photosAndStickers;
  final SplitStat mediaShared;
  final SplitStat voice;
  final SplitStat laughs;
  final StartsStat conversationStarts;
  final WordStat customWord;
  final StreakStat streak;
  final SilentDaysStat silentDays;
  final MostActiveDayStat mostActiveDay;
  final FastestReplierStat fastestReplier;

  Map<String, Object?> toJson() => {
        'source': source.name,
        'participants': participants,
        'requestedPeriod': requestedPeriod.name,
        'effectivePeriod': effectivePeriod.name,
        'startDate': startDate,
        'endDate': endDate,
        'days': days,
        'cardVariant': cardVariant.name,
        'totalMessages': totalMessages.toJson(),
        'reels': reels.toJson(),
        'photosAndStickers': photosAndStickers.toJson(),
        'mediaShared': mediaShared.toJson(),
        'voice': voice.toJson(),
        'laughs': laughs.toJson(),
        'conversationStarts': conversationStarts.toJson(),
        'customWord': customWord.toJson(),
        'streak': streak.toJson(),
        'silentDays': silentDays.toJson(),
        'mostActiveDay': mostActiveDay.toJson(),
        'fastestReplier': fastestReplier.toJson(),
      };
}
