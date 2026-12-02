import 'dart:ui' show Color;

import 'package:flashback_core/flashback_core.dart';

import '../../phrases/phrases.dart';
import '../../theme/colors.dart';

/// The tappable parts of the card, in reveal order.
enum TileId {
  messages,
  media,
  streak,
  laughs,

  /// Voice messages on the typed and Instagram cards.
  voice,

  /// Replaces [voice] on the untyped WhatsApp card.
  mostActiveDay,
  starts,
  silent,
  word,
  fastest,
}

/// A value on the card. A [count] of 3 or more is shown in digits and counts
/// up from zero during the reveal; everything else is fixed text.
class TileValue {
  /// Fixed text: a name, a date, or one of the forms without a numeral
  /// («يوم واحد», «يومان», «ولا يوم»).
  const TileValue.text(this.text) : count = null, prefix = '', suffix = '';

  /// [prefix] + digits + [suffix]; [text] is the final string.
  const TileValue.count(
    int this.count, {
    required this.text,
    this.prefix = '',
    this.suffix = '',
  });

  final String text;
  final int? count;
  final String prefix;
  final String suffix;

  bool get countsUp => count != null;

  /// Only digits and separators: laid out left to right.
  bool get isNumberOnly => countsUp && prefix.isEmpty && suffix.isEmpty;
}

/// How a small tile is painted.
enum TileLook { lime, surface }

class SmallTile {
  const SmallTile({
    required this.id,
    required this.label,
    required this.value,
    this.look = TileLook.surface,
    this.valueColor = FbColors.text,
    this.valueSize = 20,
  });

  final TileId id;
  final String label;
  final TileValue value;
  final TileLook look;
  final Color valueColor;
  final double valueSize;
}

class FastestStrip {
  const FastestStrip({
    required this.label,
    required this.name,
    required this.nameColor,
    required this.within,
  });

  final String label;

  /// The faster person's name, or "tie".
  final String name;
  final Color nameColor;
  final String within;
}

/// Everything the summary card shows, as plain text and numbers.
class CardData {
  const CardData({
    required this.source,
    required this.variant,
    required this.periodLabel,
    required this.sourceLabel,
    required this.nameA,
    required this.and,
    required this.nameB,
    required this.total,
    required this.totalUnit,
    required this.shareA,
    required this.mediaLabel,
    required this.media,
    required this.tiles,
    required this.fastest,
    required this.footer,
    required this.dateRange,
  });

  final ChatSource source;
  final CardVariant variant;
  final String periodLabel;
  final String sourceLabel;
  final String nameA;
  final String and;
  final String nameB;
  final int total;
  final String totalUnit;

  /// The first person's share of the messages, 0 to 1.
  final double shareA;
  final String mediaLabel;
  final int media;

  /// Five or six small tiles (six with a custom word).
  final List<SmallTile> tiles;

  /// Null when the stat is unavailable: the strip is hidden entirely.
  final FastestStrip? fastest;
  final String footer;

  /// The dates the card covers.
  final String dateRange;

  /// Every tappable tile, in the order the reveal shows them.
  List<TileId> get revealOrder => [
    TileId.messages,
    TileId.media,
    for (final t in tiles) t.id,
    if (fastest != null) TileId.fastest,
  ];
}

Color _personColor(int index) =>
    index == 0 ? FbColors.personA : FbColors.personB;

/// True when dates need their year. A window of up to a year contains every
/// day-and-month at most once, so «3 مارس» is unambiguous there; a longer
/// whole-chat window is not.
bool needsYear(AnalysisResult r) => r.days > 365;

/// A count as it stands on the card: digits that count up from 3 upwards,
/// the natural fixed form below.
TileValue _counted(Phrases p, int n, Counted c) {
  final text = p.countCard(n, c);
  if (n < 3) return TileValue.text(text);
  final digits = p.digits(n);
  final at = text.indexOf(digits);
  if (at < 0) return TileValue.text(text);
  return TileValue.count(
    n,
    text: text,
    prefix: text.substring(0, at),
    suffix: text.substring(at + digits.length),
  );
}

SplitStat _mediaStat(AnalysisResult r) => switch (r.cardVariant) {
  CardVariant.typed => r.photosAndStickers,
  CardVariant.untyped => r.mediaShared,
  CardVariant.instagram => r.reels,
};

/// Builds the card's content from a result (docs/plan.md, section 12).
CardData buildCardData(AnalysisResult r, List<Person> people, Phrases p) {
  final variant = r.cardVariant;
  final total = r.totalMessages.total;
  final days = r.days;

  final starts = r.conversationStarts;
  final leader = starts.leader;
  final silent = r.silentDays.count;
  final silentText = p.silentValue(silent, days);
  final silentDigits = p.digits(silent);
  final silentAt = silent >= 3 ? silentText.indexOf(silentDigits) : -1;

  final tiles = <SmallTile>[
    SmallTile(
      id: TileId.streak,
      label: p.streakLabel,
      value: _counted(p, r.streak.days, Counted.day),
      look: TileLook.lime,
      valueColor: FbColors.background,
    ),
    SmallTile(
      id: TileId.laughs,
      label: p.laughsLabel,
      value: TileValue.count(r.laughs.total, text: p.digits(r.laughs.total)),
    ),
    if (variant == CardVariant.untyped)
      SmallTile(
        id: TileId.mostActiveDay,
        label: p.mostActiveDayLabel,
        value: TileValue.text(p.date(r.mostActiveDay.date)),
        valueSize: 16,
      )
    else
      SmallTile(
        id: TileId.voice,
        label: p.voiceLabel,
        value: TileValue.count(r.voice.total, text: p.digits(r.voice.total)),
      ),
    SmallTile(
      id: TileId.starts,
      label: p.startsLabel(leader == null ? null : people[leader].gender),
      value: TileValue.text(leader == null ? p.tie : people[leader].name),
      valueColor: leader == null ? FbColors.text : _personColor(leader),
    ),
    SmallTile(
      id: TileId.silent,
      label: p.silentLabel,
      value: silentAt < 0
          ? TileValue.text(silentText)
          : TileValue.count(
              silent,
              text: silentText,
              prefix: silentText.substring(0, silentAt),
              suffix: silentText.substring(silentAt + silentDigits.length),
            ),
      valueColor: silent == 0 || isFewSilentDays(silent, days)
          ? FbColors.lime
          : FbColors.text,
    ),
    if (r.customWord.available && r.customWord.word != null)
      SmallTile(
        id: TileId.word,
        label: p.quoted(r.customWord.word!),
        value: _counted(p, r.customWord.total, Counted.time),
        valueColor: FbColors.violetPale,
      ),
  ];

  FastestStrip? fastest;
  final fr = r.fastestReplier;
  if (fr.available) {
    // A winner shows their own time. On a tie the strip shows the slower of
    // the two times, which is true for both people.
    final winner = fr.winner;
    final a = fr.perSender[0].medianSeconds ?? 0;
    final b = fr.perSender[1].medianSeconds ?? 0;
    final shown = winner ?? (b > a ? 1 : 0);
    final side = fr.perSender[shown];
    fastest = FastestStrip(
      label: p.fastestLabel,
      name: winner == null ? p.tie : people[winner].name,
      nameColor: winner == null ? FbColors.text : _personColor(winner),
      within: p.stripWithin(
        side.withinValue ?? 0,
        side.withinUnit ?? underMinuteUnit,
      ),
    );
  }

  return CardData(
    source: r.source,
    variant: variant,
    periodLabel: p.periodLabel(r.effectivePeriod),
    sourceLabel: p.sourceLabel(r.source),
    nameA: people[0].name,
    and: p.and,
    nameB: people[1].name,
    total: total,
    totalUnit: p.unitAfterDigits(total, Counted.message),
    shareA: total == 0 ? 0.5 : r.totalMessages.perSender[0] / total,
    mediaLabel: p.mediaTileLabel(variant),
    media: _mediaStat(r).total,
    tiles: tiles,
    fastest: fastest,
    footer: p.footer,
    dateRange: p.footerRange(r.startDate, r.endDate),
  );
}

// --- bottom sheets -------------------------------------------------------------

/// One person's line in a sheet: name, value and a bar.
class SheetRow {
  const SheetRow({
    required this.name,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String name;
  final String value;

  /// Bar length, 0 to 1.
  final double fraction;
  final Color color;
}

/// The content of a tile's bottom sheet.
class SheetContent {
  const SheetContent({
    required this.title,
    required this.headline,
    this.rows = const [],
    this.notes = const [],
  });

  final String title;
  final String headline;
  final List<SheetRow> rows;

  /// Sentences from the phrase builders, one paragraph each.
  final List<String> notes;
}

/// The shortest bar a sheet draws, so a bar is never empty.
const double minSheetBar = 0.06;

/// Floor for the faster median when scaling the slower bar: half a minute.
/// A median of 0 (minute-precision files) would otherwise empty the bar.
const double replyBarFloorSeconds = 30;

/// Bar lengths of the reply-speed sheet, for medians [a] and [b] in seconds.
/// On a tie both are full. Otherwise the faster bar is full and the slower
/// one is max(faster, 30 s) / slower, never shorter than [minSheetBar].
List<double> replyBars(double a, double b, {required bool tie}) {
  if (tie || a == b) return const [1, 1];
  final faster = a < b ? a : b;
  final slower = a < b ? b : a;
  final floor = faster < replyBarFloorSeconds ? replyBarFloorSeconds : faster;
  final scaled = (floor / slower).clamp(minSheetBar, 1.0).toDouble();
  return a < b ? [1, scaled] : [scaled, 1];
}

/// At most this many silent-day ranges are listed in the sheet.
const int maxListedSilentRanges = 12;

double _share(int part, int total) => total <= 0 ? 0 : part / total;

List<SheetRow> _splitRows(
  List<Person> people,
  List<int> perSender,
  String Function(int n) value,
) {
  final total = perSender[0] + perSender[1];
  return [
    for (var i = 0; i < 2; i++)
      SheetRow(
        name: people[i].name,
        value: value(perSender[i]),
        fraction: _share(perSender[i], total),
        color: _personColor(i),
      ),
  ];
}

/// The sentence under a per-person split: who has more and by how much, a
/// tie, or nothing at all.
String _splitSentence(
  List<Person> people,
  List<int> perSender, {
  required String Function(Person leader, Person other, int diff) more,
  required String tie,
  required String none,
}) {
  final a = perSender[0];
  final b = perSender[1];
  if (a + b == 0) return none;
  if (a == b) return tie;
  return a > b
      ? more(people[0], people[1], a - b)
      : more(people[1], people[0], b - a);
}

/// Builds the bottom sheet of [tile]: sentences from the phrase builders and
/// per-person bars or dates.
SheetContent buildSheet(
  TileId tile,
  AnalysisResult r,
  List<Person> people,
  Phrases p,
) {
  final year = needsYear(r);
  final variant = r.cardVariant;
  switch (tile) {
    case TileId.messages:
      final s = r.totalMessages;
      return SheetContent(
        title: p.messagesTitle,
        headline: p.countCard(s.total, Counted.message),
        rows: _splitRows(people, s.perSender, p.digits),
        notes: [
          _splitSentence(
            people,
            s.perSender,
            more: p.moreMessages,
            tie: p.tieSentence,
            none: p.tieSentence,
          ),
        ],
      );

    case TileId.media:
      final s = _mediaStat(r);
      return SheetContent(
        title: p.mediaTitle(variant),
        headline: p.mediaHeadline(s.total, variant),
        rows: _splitRows(people, s.perSender, p.digits),
        notes: [
          _splitSentence(
            people,
            s.perSender,
            more: (l, o, d) => p.moreMedia(l, o, d, variant),
            tie: p.tieSentence,
            none: p.noMedia(variant),
          ),
          if (variant == CardVariant.untyped) p.untypedMediaNote,
        ],
      );

    case TileId.streak:
      final s = r.streak;
      return SheetContent(
        title: p.streakTitle,
        headline: p.countCard(s.days, Counted.day),
        notes: [p.streakSentence(s.days, s.startDate, s.endDate, year: year)],
      );

    case TileId.laughs:
      final s = r.laughs;
      return SheetContent(
        title: p.laughsTitle,
        headline: p.countCard(s.total, Counted.laugh),
        rows: _splitRows(people, s.perSender, p.digits),
        notes: [
          _splitSentence(
            people,
            s.perSender,
            more: p.moreLaughs,
            tie: p.tieSentence,
            none: p.noLaughs,
          ),
        ],
      );

    case TileId.voice:
      final s = r.voice;
      return SheetContent(
        title: p.voiceTitle,
        headline: p.countCard(s.total, Counted.voiceMessage),
        rows: _splitRows(people, s.perSender, p.digits),
        notes: [
          _splitSentence(
            people,
            s.perSender,
            more: p.moreVoice,
            tie: p.tieSentence,
            none: p.noVoice,
          ),
        ],
      );

    case TileId.mostActiveDay:
      final s = r.mostActiveDay;
      return SheetContent(
        title: p.mostActiveDayTitle,
        headline: p.date(s.date, year: year),
        rows: _splitRows(people, s.perSender, p.digits),
        notes: [p.mostActiveDaySentence(s.total)],
      );

    case TileId.starts:
      final s = r.conversationStarts;
      final leader = s.leader;
      return SheetContent(
        title: p.startsTitle,
        headline: p.startsHeadline(leader == null ? null : people[leader]),
        rows: _splitRows(
          people,
          s.perSender,
          (n) => p.countCard(n, Counted.time),
        ),
        notes: [
          _splitSentence(
            people,
            s.perSender,
            more: p.moreStarts,
            tie: p.tieSentence,
            none: p.noStarts,
          ),
        ],
      );

    case TileId.silent:
      final s = r.silentDays;
      final listed = s.ranges.take(maxListedSilentRanges).toList();
      final hidden = s.ranges.length - listed.length;
      return SheetContent(
        title: p.silentTitle,
        headline: p.silentHeadline(s.count, r.days),
        notes: [
          if (s.count == 0)
            p.noSilentDays
          else
            [
              for (final range in listed)
                p.dateRange(
                  range.startDate,
                  range.endDate,
                  range.days,
                  year: year,
                ),
              if (hidden > 0) p.andMore(hidden),
            ].join(p.languageCode == 'ar' ? '، ' : ', '),
        ],
      );

    case TileId.word:
      final s = r.customWord;
      final word = s.word ?? '';
      return SheetContent(
        title: p.wordTitle(word),
        headline: p.countCard(s.total, Counted.time),
        rows: _splitRows(people, s.perSender, p.digits),
        notes: [
          _splitSentence(
            people,
            s.perSender,
            more: (l, o, d) => p.moreWord(l, o, d, word),
            tie: p.tieSentence,
            none: p.noWord(word),
          ),
        ],
      );

    case TileId.fastest:
      final s = r.fastestReplier;
      final winner = s.winner;
      final medians = [for (final side in s.perSender) side.medianSeconds ?? 0];
      final bars = replyBars(medians[0], medians[1], tie: winner == null);
      String value(int i) => p.replyDuration(
        s.perSender[i].withinValue ?? 0,
        s.perSender[i].withinUnit ?? underMinuteUnit,
      );
      final first = winner ?? 0;
      final second = 1 - first;
      return SheetContent(
        title: p.fastestTitle,
        headline: p.fastestHeadline(winner == null ? null : people[winner]),
        rows: [
          for (var i = 0; i < 2; i++)
            SheetRow(
              name: people[i].name,
              value: value(i),
              fraction: bars[i],
              color: _personColor(i),
            ),
        ],
        notes: [
          if (winner == null)
            p.replyTieSentence
          else
            p.replySentence(
              people[first],
              s.perSender[first].withinValue ?? 0,
              s.perSender[first].withinUnit ?? underMinuteUnit,
              people[second],
              s.perSender[second].withinValue ?? 0,
              s.perSender[second].withinUnit ?? underMinuteUnit,
            ),
          p.replyNote,
        ],
      );
  }
}
