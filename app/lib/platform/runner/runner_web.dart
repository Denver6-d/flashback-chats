import 'package:flashback_core/flashback_core.dart';

import 'analysis_runner.dart';

AnalysisRunner createAnalysisRunner() => const UnavailableRunner();

/// Web placeholder until the web milestone (M3) adds the Web Worker runner.
/// There is deliberately no main-thread fallback (docs/plan.md, section 9.2).
class UnavailableRunner implements AnalysisRunner {
  const UnavailableRunner();

  @override
  Future<ChatInspection> inspect(String path, {RunnerProgress? onProgress}) =>
      Future.error(const AnalysisFailure('no runner on the web yet'));

  @override
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    RunnerProgress? onProgress,
  }) => Future.error(const AnalysisFailure('no runner on the web yet'));

  @override
  void cancel() {}

  @override
  void dispose() {}
}
