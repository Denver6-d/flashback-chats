import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback_core/flashback_core.dart';

const ali = Person('علي', Gender.he);
const sara = Person('سارة', Gender.she);
const arabicPeople = [ali, sara];
const englishPeople = [Person('Ali', Gender.he), Person('Sara', Gender.she)];

SplitStat split(List<int> perSender) => SplitStat(
  available: true,
  total: perSender[0] + perSender[1],
  perSender: perSender,
);

/// An invented result. The defaults are the sample numbers of the designs
/// (docs/design, 07 to 09): 12,480 messages over the last year.
AnalysisResult sampleResult({
  ChatSource source = ChatSource.whatsapp,
  CardVariant variant = CardVariant.typed,
  Period period = Period.lastYear,
  String start = '2025-12-03',
  String end = '2026-12-02',
  int days = 365,
  List<int> messages = const [6490, 5990],
  List<int> media = const [240, 346],
  List<int> voice = const [201, 111],
  List<int> laughs = const [470, 734],
  List<int> starts = const [140, 201],
  String? word = 'صباح الخير',
  List<int> wordCounts = const [61, 27],
  int streakDays = 47,
  String streakStart = '2026-03-03',
  String streakEnd = '2026-04-18',
  List<SilentRange> silent = const [
    SilentRange('2026-06-12', '2026-06-12', 1),
    SilentRange('2026-08-02', '2026-08-02', 1),
    SilentRange('2026-10-19', '2026-10-19', 1),
  ],
  String activeDay = '2026-02-14',
  List<int> activeDayCounts = const [290, 322],
  bool fastest = true,
  int? winner = 1,

  /// Replies within an hour, of 400 per person.
  List<int> withinHour = const [364, 388],
  List<int> overDay = const [2, 0],
  bool byLongWaits = false,
  List<WithinTime> usual = const [
    WithinTime(8, 'minute'),
    WithinTime(3, 'minute'),
  ],
  List<WithinTime> longest = const [
    WithinTime(3, 'day'),
    WithinTime(9, 'hour'),
  ],
  List<String> longestFrom = const ['2026-03-12', '2026-07-01'],
}) {
  final mediaStat = split(media);
  const none = SplitStat.unavailable();
  return AnalysisResult(
    source: source,
    participants: const ['A', 'B'],
    requestedPeriod: period,
    effectivePeriod: period,
    startDate: start,
    endDate: end,
    days: days,
    cardVariant: variant,
    totalMessages: split(messages),
    reels: variant == CardVariant.instagram ? mediaStat : none,
    photosAndStickers: variant == CardVariant.typed ? mediaStat : none,
    mediaShared: variant == CardVariant.instagram ? none : mediaStat,
    voice: variant == CardVariant.untyped ? none : split(voice),
    laughs: split(laughs),
    conversationStarts: StartsStat(
      total: starts[0] + starts[1],
      perSender: starts,
      leader: starts[0] == starts[1] ? null : (starts[0] > starts[1] ? 0 : 1),
    ),
    customWord: WordStat(
      available: word != null,
      word: word,
      total: word == null ? 0 : wordCounts[0] + wordCounts[1],
      perSender: word == null ? const [0, 0] : wordCounts,
    ),
    streak: StreakStat(
      days: streakDays,
      startDate: streakStart,
      endDate: streakEnd,
    ),
    silentDays: SilentDaysStat(
      count: silent.fold(0, (sum, r) => sum + r.days),
      ranges: silent,
    ),
    mostActiveDay: MostActiveDayStat(
      date: activeDay,
      total: activeDayCounts[0] + activeDayCounts[1],
      perSender: activeDayCounts,
    ),
    fastestReplier: FastestReplierStat(
      available: fastest,
      perSender: [
        for (var i = 0; i < 2; i++)
          ReplierSide(
            replies: fastest ? 400 : 3,
            withinHour: fastest ? withinHour[i] : 3,
            overDay: fastest ? overDay[i] : 0,
            percent: fastest ? sharePercent(withinHour[i], 400) : 100,
            usualSeconds: 60,
            usual: usual[i],
            longestSeconds: 3600,
            longest: longest[i],
            longestFrom: longestFrom[i],
          ),
      ],
      winner: fastest ? winner : null,
      tie: fastest && winner == null,
      byLongWaits: byLongWaits,
      sharedPercent: fastest
          ? sharePercent(withinHour[0] + withinHour[1], 800)
          : null,
    ),
  );
}

/// The untyped WhatsApp design sample (09): 898 media, busiest day 14 Feb.
AnalysisResult untypedSample() =>
    sampleResult(variant: CardVariant.untyped, media: const [380, 518]);

/// The Instagram design sample (08): 1,700 reels.
AnalysisResult instagramSample() => sampleResult(
  source: ChatSource.instagram,
  variant: CardVariant.instagram,
  media: const [520, 1180],
);

ResultView viewOf(
  AnalysisResult result, {
  List<Person> people = arabicPeople,
  RevealMemory? reveal,
}) => ResultView(
  result: result,
  people: people,
  reveal: reveal ?? RevealMemory(),
);
