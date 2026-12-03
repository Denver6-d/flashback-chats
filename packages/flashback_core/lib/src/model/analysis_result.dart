import '../stats/card_variant.dart';
import '../stats/fastest_replier.dart';
import 'message_kind.dart';
import 'period.dart';

List<int> _ints(Object? list) =>
    [for (final v in list! as List<Object?>) (v! as num).toInt()];

Map<String, Object?> _map(Object? value) =>
    (value! as Map<Object?, Object?>).cast<String, Object?>();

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

  factory SplitStat.fromJson(Map<String, Object?> json) => SplitStat(
        available: json['available']! as bool,
        total: (json['total']! as num).toInt(),
        perSender: _ints(json['perSender']),
      );

  /// False when this export cannot support the stat (for example voice
  /// messages in a WhatsApp export without media types).
  final bool available;
  final int total;
  final List<int> perSender;

  Map<String, Object?> toJson() =>
      {'available': available, 'total': total, 'perSender': perSender};
}

/// Who starts conversations (plan section 8).
class StartsStat {
  const StartsStat({
    required this.total,
    required this.perSender,
    required this.leader,
  });

  factory StartsStat.fromJson(Map<String, Object?> json) => StartsStat(
        total: (json['total']! as num).toInt(),
        perSender: _ints(json['perSender']),
        leader: (json['leader'] as num?)?.toInt(),
      );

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

  factory WordStat.fromJson(Map<String, Object?> json) => WordStat(
        available: json['available']! as bool,
        word: json['word'] as String?,
        total: (json['total']! as num).toInt(),
        perSender: _ints(json['perSender']),
      );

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

  factory StreakStat.fromJson(Map<String, Object?> json) => StreakStat(
        days: (json['days']! as num).toInt(),
        startDate: json['startDate']! as String,
        endDate: json['endDate']! as String,
      );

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

  factory SilentRange.fromJson(Map<String, Object?> json) => SilentRange(
        json['startDate']! as String,
        json['endDate']! as String,
        (json['days']! as num).toInt(),
      );

  final String startDate;
  final String endDate;
  final int days;

  Map<String, Object?> toJson() =>
      {'startDate': startDate, 'endDate': endDate, 'days': days};
}

/// Days in the window with no messages, grouped into ranges.
class SilentDaysStat {
  const SilentDaysStat({required this.count, required this.ranges});

  factory SilentDaysStat.fromJson(Map<String, Object?> json) => SilentDaysStat(
        count: (json['count']! as num).toInt(),
        ranges: [
          for (final r in json['ranges']! as List<Object?>)
            SilentRange.fromJson(_map(r)),
        ],
      );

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

  factory MostActiveDayStat.fromJson(Map<String, Object?> json) =>
      MostActiveDayStat(
        date: json['date']! as String,
        total: (json['total']! as num).toInt(),
        perSender: _ints(json['perSender']),
      );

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

Map<String, Object?>? _timeJson(WithinTime? t) =>
    t == null ? null : {'value': t.value, 'unit': t.unit};

WithinTime? _time(Object? json) {
  if (json == null) return null;
  final map = _map(json);
  return WithinTime((map['value']! as num).toInt(), map['unit']! as String);
}

/// How one person replies. Everything but the counts is null when this person
/// has no reply in the window.
class ReplierSide {
  const ReplierSide({
    required this.replies,
    required this.withinHour,
    required this.overDay,
    required this.percent,
    required this.usualSeconds,
    required this.usual,
    required this.longestSeconds,
    required this.longest,
    required this.longestFrom,
  });

  const ReplierSide.none()
      : replies = 0,
        withinHour = 0,
        overDay = 0,
        percent = null,
        usualSeconds = null,
        usual = null,
        longestSeconds = null,
        longest = null,
        longestFrom = null;

  factory ReplierSide.fromJson(Map<String, Object?> json) => ReplierSide(
        replies: (json['replies']! as num).toInt(),
        withinHour: (json['withinHour']! as num).toInt(),
        overDay: (json['overDay']! as num).toInt(),
        percent: (json['percent'] as num?)?.toInt(),
        usualSeconds: (json['usualSeconds'] as num?)?.toDouble(),
        usual: _time(json['usual']),
        longestSeconds: (json['longestSeconds'] as num?)?.toDouble(),
        longest: _time(json['longest']),
        longestFrom: json['longestFrom'] as String?,
      );

  /// Replies, as the turn classifier decides.
  final int replies;

  /// How many of [replies] came within an hour.
  final int withinHour;

  /// How many of [replies] came after more than 24 hours.
  final int overDay;

  /// [withinHour] of [replies] as a whole percentage (see [sharePercent]).
  final int? percent;

  /// The median wait while chatting (waits under six hours only); null when
  /// every wait was longer.
  final double? usualSeconds;
  final WithinTime? usual;

  /// The longest this person left the other waiting for a reply.
  final double? longestSeconds;
  final WithinTime? longest;

  /// The day that wait began: the first message left without an answer. It
  /// can lie before the window.
  final String? longestFrom;

  Map<String, Object?> toJson() => {
        'replies': replies,
        'withinHour': withinHour,
        'overDay': overDay,
        'percent': percent,
        'usualSeconds': usualSeconds,
        'usual': _timeJson(usual),
        'longestSeconds': longestSeconds,
        'longest': _timeJson(longest),
        'longestFrom': longestFrom,
      };
}

/// Fastest replier: who sends more of their replies within an hour. When
/// [available] is false the card hides the strip.
class FastestReplierStat {
  const FastestReplierStat({
    required this.available,
    required this.perSender,
    required this.winner,
    required this.tie,
    required this.byLongWaits,
    required this.sharedPercent,
  });

  factory FastestReplierStat.fromJson(Map<String, Object?> json) =>
      FastestReplierStat(
        available: json['available']! as bool,
        perSender: [
          for (final s in json['perSender']! as List<Object?>)
            ReplierSide.fromJson(_map(s)),
        ],
        winner: (json['winner'] as num?)?.toInt(),
        tie: json['tie']! as bool,
        byLongWaits: json['byLongWaits']! as bool,
        sharedPercent: (json['sharedPercent'] as num?)?.toInt(),
      );

  /// Both people have at least ten replies in the window.
  final bool available;
  final List<ReplierSide> perSender;

  /// Index of the faster person; null on a tie or when unavailable.
  final int? winner;
  final bool tie;

  /// The shares were too close; fewer waits over 24 hours named the winner,
  /// whose share can then be the slightly lower one.
  final bool byLongWaits;

  /// The share within an hour over both people's replies together; a tie
  /// shows it. It always lies between the two people's own shares. Null when
  /// unavailable.
  final int? sharedPercent;

  Map<String, Object?> toJson() => {
        'available': available,
        'perSender': [for (final s in perSender) s.toJson()],
        'winner': winner,
        'tie': tie,
        'byLongWaits': byLongWaits,
        'sharedPercent': sharedPercent,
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

  /// Rebuilds a result from [toJson] output: this is how it crosses from the
  /// analysis isolate or web worker to the UI.
  factory AnalysisResult.fromJson(Map<String, Object?> json) => AnalysisResult(
        source: ChatSource.values.byName(json['source']! as String),
        participants: [
          for (final p in json['participants']! as List<Object?>) p! as String,
        ],
        requestedPeriod:
            Period.values.byName(json['requestedPeriod']! as String),
        effectivePeriod:
            Period.values.byName(json['effectivePeriod']! as String),
        startDate: json['startDate']! as String,
        endDate: json['endDate']! as String,
        days: (json['days']! as num).toInt(),
        cardVariant: CardVariant.values.byName(json['cardVariant']! as String),
        totalMessages: SplitStat.fromJson(_map(json['totalMessages'])),
        reels: SplitStat.fromJson(_map(json['reels'])),
        photosAndStickers: SplitStat.fromJson(_map(json['photosAndStickers'])),
        mediaShared: SplitStat.fromJson(_map(json['mediaShared'])),
        voice: SplitStat.fromJson(_map(json['voice'])),
        laughs: SplitStat.fromJson(_map(json['laughs'])),
        conversationStarts:
            StartsStat.fromJson(_map(json['conversationStarts'])),
        customWord: WordStat.fromJson(_map(json['customWord'])),
        streak: StreakStat.fromJson(_map(json['streak'])),
        silentDays: SilentDaysStat.fromJson(_map(json['silentDays'])),
        mostActiveDay: MostActiveDayStat.fromJson(_map(json['mostActiveDay'])),
        fastestReplier:
            FastestReplierStat.fromJson(_map(json['fastestReplier'])),
      );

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
