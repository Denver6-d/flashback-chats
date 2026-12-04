import 'package:flashback_core/flashback_core.dart';

import '../../phrases/phrases.dart';
import '../../platform/runner/analysis_runner.dart';

/// What the user chose on the setup screen.
class SetupChoices {
  const SetupChoices({
    required this.people,
    required this.period,
    required this.customWord,
  });

  /// The two sides, in the order of the export's participants.
  final List<Person> people;
  final Period period;

  /// Null when the user left the field empty.
  final String? customWord;
}

/// Remembers whether a result's reveal animation has already played, so it
/// plays on the first open only.
class RevealMemory {
  bool played = false;
}

/// A finished analysis, ready for the result screen.
class ResultView {
  const ResultView({
    required this.result,
    required this.people,
    required this.reveal,
    this.demo = false,
  });

  final AnalysisResult result;
  final List<Person> people;
  final RevealMemory reveal;

  /// A sample chat that ships with the app: the card says so, and shows the
  /// two people in the app's language.
  final bool demo;
}

/// One picked chat: the runner that holds it in the background and what the
/// inspection found. Lives from the setup screen until the user leaves it.
class ChatSession {
  ChatSession({
    required this.runner,
    required this.inspection,
    this.ownsRunner = true,
  });

  final AnalysisRunner runner;

  /// False for Instagram: the list of conversations keeps the runner, so that
  /// another one can be opened.
  final bool ownsRunner;
  final ChatInspection inspection;

  AnalysisResult? _result;
  Period? _period;
  String? _word;
  RevealMemory _reveal = RevealMemory();

  static String? _clean(String? word) {
    final w = word?.trim();
    return w == null || w.isEmpty ? null : w;
  }

  /// The last result, when it was computed with the same period and word.
  /// Opening it again must not replay the reveal animation.
  AnalysisResult? cached(Period period, String? customWord) =>
      _result != null && _period == period && _word == _clean(customWord)
      ? _result
      : null;

  /// The reveal memory of the last result.
  RevealMemory get reveal => _reveal;

  /// Computes the stats in the background and remembers them.
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    RunnerProgress? onProgress,
  }) async {
    final word = _clean(customWord);
    final result = await runner.analyze(
      period: period,
      customWord: word,
      onProgress: onProgress,
    );
    _result = result;
    _period = period;
    _word = word;
    _reveal = RevealMemory();
    return result;
  }

  /// Frees the chat held by the runner.
  void dispose() {
    if (ownsRunner) runner.dispose();
  }
}
