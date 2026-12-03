import 'package:flashback_core/flashback_core.dart';

/// Builds a chat by hand for stats tests. Sender 0 is "A", sender 1 is "B".
class Timeline {
  Timeline({this.source = ChatSource.whatsapp, this.minutePrecision = false});

  final ChatSource source;

  /// Timestamps without seconds, as on WhatsApp for Android.
  final bool minutePrecision;
  final MessageTable table = MessageTable(4);

  /// Parses `YYYY-MM-DD HH:MM` or `YYYY-MM-DD HH:MM:SS` as local wall-clock.
  static double ms(String when) =>
      DateTime.parse('${when.replaceFirst(' ', 'T')}Z')
          .millisecondsSinceEpoch
          .toDouble();

  void add(
    String when,
    int sender, {
    MessageKind kind = MessageKind.text,
    bool laugh = false,
    bool asks = false,
    int hits = 0,
  }) =>
      addAt(ms(when), sender,
          kind: kind, laugh: laugh, asks: asks, hits: hits);

  void addAt(
    double tMs,
    int sender, {
    MessageKind kind = MessageKind.text,
    bool laugh = false,
    bool asks = false,
    int hits = 0,
  }) {
    table.add(
      tMs,
      sender,
      kind,
      (laugh ? MessageTable.flagLaugh : 0) | (asks ? MessageTable.flagAsks : 0),
    );
    if (hits > 0) table.setWordHits(table.length - 1, hits);
  }

  /// A ping-pong exchange starting with A at [start]. B answers after
  /// `bDelays[i]` seconds, then A answers after `aDelays[i]` seconds, so each
  /// person gets one reply per list element. With [asks] every message has a
  /// question mark, so a late answer is a reply too. Returns the time after
  /// the last message.
  double pingPong(
    String start,
    List<int> bDelays,
    List<int> aDelays, {
    bool asks = false,
  }) {
    var t = ms(start);
    addAt(t, 0, asks: asks);
    final n = bDelays.length > aDelays.length ? bDelays.length : aDelays.length;
    for (var i = 0; i < n; i++) {
      if (i < bDelays.length) {
        t += bDelays[i] * 1000;
        addAt(t, 1, asks: asks);
      }
      if (i < aDelays.length) {
        t += aDelays[i] * 1000;
        addAt(t, 0, asks: asks);
      }
    }
    return t;
  }

  ChatMeta get meta => ChatMeta(
        source: source,
        participants: const ['A', 'B'],
        firstMs: table.timeAt(0),
        lastMs: table.timeAt(table.length - 1),
        mediaTyping: MediaTyping.full,
        minutePrecision: minutePrecision,
      );

  AnalysisResult run(Period period, {String? word}) =>
      analyze(table, meta, period: period, customWord: word);
}
