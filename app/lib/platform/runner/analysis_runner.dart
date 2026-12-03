import 'package:flashback_core/flashback_core.dart';

import '../picker/source_picker.dart';

/// Progress of the running step: [done] out of [total], in the step's own
/// unit (bytes while the file is parsed, messages while numbers are counted).
typedef RunnerProgress = void Function(int done, int total);

/// The run was cancelled by the user.
class AnalysisCancelled implements Exception {
  const AnalysisCancelled();

  @override
  String toString() => 'AnalysisCancelled';
}

/// Something failed that is not one of the core's typed errors. [detail] is a
/// short technical label (an exception type); it never holds chat content.
class AnalysisFailure implements Exception {
  const AnalysisFailure(this.detail);
  final String detail;

  @override
  String toString() => 'AnalysisFailure($detail)';
}

/// Runs one analysis session off the UI thread (docs/plan.md, sections 3.5
/// and 9): a Dart isolate on Android, a Web Worker on the web.
///
/// Only small plain data crosses back: names, counts and dates. Chat text
/// never reaches the UI thread.
abstract class AnalysisRunner {
  /// Opens the picked [file] and parses the chat. When this returns, the chat
  /// text is in the runner's memory and the file may be deleted.
  ///
  /// Throws [FlashbackException] for a file the app cannot use,
  /// [AnalysisCancelled] after [cancel], [AnalysisFailure] otherwise.
  Future<ChatInspection> inspect(PickedFile file, {RunnerProgress? onProgress});

  /// Opens the picked [parts] of an Instagram export and lists its
  /// conversations, largest first. The files must stay until the last
  /// [selectConversation].
  Future<List<IgConversation>> openInstagram(
    List<PickedFile> parts, {
    RunnerProgress? onProgress,
  });

  /// Parses one conversation of the open export. Another one may be selected
  /// afterwards.
  Future<ChatInspection> selectConversation(
    int id, {
    RunnerProgress? onProgress,
  });

  /// Computes the stats of [period], counting [customWord] when given. May be
  /// called again with other settings.
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    RunnerProgress? onProgress,
  });

  /// Stops whatever is running and frees the chat. The pending call fails
  /// with [AnalysisCancelled]. The runner cannot be used afterwards.
  void cancel();

  /// Frees the chat. Same as [cancel] when nothing is running.
  void dispose();
}
