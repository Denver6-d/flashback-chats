// One classifier for "who starts" and "fastest replier" (docs/plan.md,
// section 8.2; owner decision of 3 Dec 2026).
//
// Feed it every countable message of the whole history, in order. It says
// what each message is: the START of a conversation, a REPLY, or neither.

/// After a pause at least this long, a message may start a conversation.
const double conversationGapMs = 6 * 60 * 60 * 1000.0;

/// After a pause longer than this, a message always starts a conversation.
const double newConversationMs = 14 * 24 * 60 * 60 * 1000.0;

/// What one message is.
enum Turn {
  start,
  reply,

  /// The same person goes on; neither a start nor a reply.
  continuation,
}

/// Classifies messages one by one. Runs are consecutive messages of one
/// person; a run has a reference time (its first message) and is "awaiting"
/// when it started a conversation or asked a question, until the other person
/// replies.
class TurnClassifier {
  int _sender = -1;
  double _previousMs = 0;

  // The current run.
  double _referenceMs = 0;
  bool _awaiting = false;

  /// After [Turn.reply]: the reference time of the run it answers.
  double get answeredMs => _answeredMs;
  double _answeredMs = 0;

  /// After [Turn.reply]: the wait, from [answeredMs]. Never negative.
  double get waitMs => _waitMs;
  double _waitMs = 0;

  /// The next message: its time, its sender, and whether its text [asks]
  /// (contains "?" or "؟" outside links).
  Turn add(double tMs, int sender, {required bool asks}) {
    final first = _sender < 0;
    final gap = first ? 0.0 : tMs - _previousMs;
    final turn = first ? Turn.start : _classify(gap, sender);

    switch (turn) {
      case Turn.start:
        _referenceMs = tMs;
        _awaiting = true;
      case Turn.reply:
        _answeredMs = _referenceMs;
        final wait = tMs - _referenceMs;
        _waitMs = wait < 0 ? 0 : wait;
        _referenceMs = tMs;
        _awaiting = false;
      case Turn.continuation:
        // Follow-ups never reset the wait.
        break;
    }
    // A question anywhere in the run keeps it waiting for an answer.
    if (asks) _awaiting = true;
    _sender = sender;
    _previousMs = tMs;
    return turn;
  }

  Turn _classify(double gap, int sender) {
    if (gap > newConversationMs) return Turn.start;
    if (sender != _sender) {
      if (gap < conversationGapMs) return Turn.reply;
      // A late reply, or the conversation had ended naturally.
      return _awaiting ? Turn.reply : Turn.start;
    }
    // Re-opening after a natural end.
    if (gap >= conversationGapMs && !_awaiting) return Turn.start;
    return Turn.continuation;
  }
}
