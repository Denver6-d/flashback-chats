import 'package:flashback_core/flashback_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/picker/source_picker.dart';
import '../../platform/runner/analysis_runner.dart';
import '../../platform/services.dart';
import '../analyzing/analyzing_screen.dart';
import '../errors/error_screen.dart';
import '../guide_instagram/instagram_guide_screen.dart';
import '../guide_whatsapp/whatsapp_guide_screen.dart';
import '../result/result_screen.dart';
import '../setup/setup_screen.dart';
import 'chat_session.dart';

/// Time the progress screen stays after the work is done, so the ring is
/// seen reaching its real, final value before the next screen appears.
const Duration analyzingSettle = Duration(milliseconds: 450);

const String _guideRoute = 'whatsapp-guide';

Route<T> _page<T>(Widget child, {String? name}) => MaterialPageRoute<T>(
  settings: RouteSettings(name: name),
  builder: (_) => child,
);

/// The progress screen fades in: it takes the place of a screen, it is not
/// the "next" one.
Route<T> _fade<T>(Widget child) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 180),
  reverseTransitionDuration: const Duration(milliseconds: 120),
  pageBuilder: (_, _, _) => child,
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

bool _isGuideOrFirst(Route<dynamic> route) =>
    route.settings.name == _guideRoute || route.isFirst;

/// The app's linear flow (docs/plan.md, section 2):
/// pick → inspect → setup → analyse → result.
abstract final class ChatFlow {
  static void openInstagramGuide(BuildContext context) {
    Navigator.of(context).push(_page<void>(const InstagramGuideScreen()));
  }

  static void openWhatsAppGuide(BuildContext context) {
    Navigator.of(context).push(
      _page<void>(
        const WhatsAppGuideScreen(onPickFile: pickWhatsAppFile),
        name: _guideRoute,
      ),
    );
  }

  /// Picks an export, inspects it in the background and opens the setup
  /// screen, or the error screen that fits. [context] is the guide screen.
  ///
  /// The picker's cache copy is deleted as soon as the inspection ends,
  /// whatever its outcome: by then the chat text is in the runner's memory.
  static Future<void> pickWhatsAppFile(BuildContext context) async {
    final services = Services.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);

    if (!services.picker.isSupported) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.pickNotAvailable)));
      return;
    }

    ErrorKind? error;
    var errorReplacesProgress = true;
    PickedFile? file;
    try {
      file = await services.picker.pickChatFile();
    } on Exception {
      error = ErrorKind.unexpected;
      errorReplacesProgress = false;
    }

    if (file != null) {
      final picked = file;
      final runner = services.newRunner();
      final progress = ValueNotifier(
        const AnalyzingProgress(AnalyzingStage.opening),
      );
      var cancelled = false;
      void cancel() {
        if (cancelled) return;
        cancelled = true;
        runner.cancel();
        navigator.pop();
      }

      navigator.push(
        _fade<void>(AnalyzingScreen(progress: progress, onCancel: cancel)),
      );

      try {
        final ChatInspection inspection;
        try {
          inspection = await runner.inspect(
            picked.path,
            onProgress: (done, total) => progress.value = AnalyzingProgress(
              AnalyzingStage.sorting,
              done: done,
              total: total,
            ),
          );
        } finally {
          await services.picker.discard(picked);
        }
        progress.value = const AnalyzingProgress(
          AnalyzingStage.sorting,
          done: 1,
          total: 1,
        );
        await Future<void>.delayed(analyzingSettle);
        if (cancelled) return;
        final session = ChatSession(runner: runner, inspection: inspection);
        navigator.pushReplacement(
          _page<void>(SetupScreen(session: session, onSubmit: runAnalysis)),
        );
        return;
      } on AnalysisCancelled {
        // The user cancelled: the progress screen is already closed.
        return;
      } on FlashbackException catch (e) {
        runner.dispose();
        error = errorKindFor(e.code);
      } on Object {
        runner.dispose();
        error = ErrorKind.unexpected;
      }
      if (cancelled) return;
    }

    if (error == null) return; // the user closed the picker
    final action = await _showError(
      navigator,
      error,
      replace: errorReplacesProgress,
    );
    if (action == ErrorAction.pickAgain && context.mounted) {
      await pickWhatsAppFile(context);
    }
  }

  /// Computes the stats for [choices] and opens the result. A result already
  /// computed with the same period and word opens directly, without the
  /// progress screen. [context] is the setup screen.
  static Future<void> runAnalysis(
    BuildContext context,
    ChatSession session,
    SetupChoices choices,
  ) async {
    final navigator = Navigator.of(context);

    final cached = session.cached(choices.period, choices.customWord);
    if (cached != null) {
      navigator.push(
        _page<void>(
          ResultScreen(
            view: ResultView(
              result: cached,
              people: choices.people,
              reveal: session.reveal,
            ),
          ),
        ),
      );
      return;
    }

    final total = session.inspection.messages;
    final progress = ValueNotifier(
      AnalyzingProgress(AnalyzingStage.counting, total: total),
    );
    var cancelled = false;
    void cancel() {
      if (cancelled) return;
      cancelled = true;
      // A cancelled runner cannot be used again, so go back to the guide.
      session.runner.cancel();
      navigator.popUntil(_isGuideOrFirst);
    }

    navigator.push(
      _fade<void>(AnalyzingScreen(progress: progress, onCancel: cancel)),
    );

    ErrorKind? error;
    try {
      final result = await session.analyze(
        period: choices.period,
        customWord: choices.customWord,
        onProgress: (done, total) => progress.value = AnalyzingProgress(
          AnalyzingStage.counting,
          done: done,
          total: total,
        ),
      );
      progress.value = AnalyzingProgress(
        AnalyzingStage.counting,
        done: total,
        total: total,
      );
      await Future<void>.delayed(analyzingSettle);
      if (cancelled) return;
      navigator.pushReplacement(
        _page<void>(
          ResultScreen(
            view: ResultView(
              result: result,
              people: choices.people,
              reveal: session.reveal,
            ),
          ),
        ),
      );
      return;
    } on AnalysisCancelled {
      return; // already back on the guide
    } on FlashbackException catch (e) {
      error = errorKindFor(e.code);
    } on Object {
      error = ErrorKind.unexpected;
    }
    if (cancelled) return;
    // The chat cannot be analysed: leave the setup screen too.
    navigator.popUntil(_isGuideOrFirst);
    await _showError(navigator, error, replace: false);
  }

  /// Shows an error screen and completes with the button the user chose.
  /// With [replace] it takes the place of the progress screen.
  static Future<ErrorAction?> _showError(
    NavigatorState navigator,
    ErrorKind kind, {
    required bool replace,
  }) {
    final route = _page<ErrorAction>(
      ErrorScreen(kind: kind, onAction: (action) => navigator.pop(action)),
    );
    return replace
        ? navigator.pushReplacement<ErrorAction, void>(route)
        : navigator.push<ErrorAction>(route);
  }
}
