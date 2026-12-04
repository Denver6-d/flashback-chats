import 'dart:async';

import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/phrases.dart';
import '../../platform/picker/source_picker.dart';
import '../../platform/runner/analysis_runner.dart';
import '../../platform/services.dart';
import '../../platform/share/incoming_shares.dart';
import '../analyzing/analyzing_screen.dart';
import '../demo/demo_chat.dart';
import '../errors/error_screen.dart';
import '../guide_instagram/instagram_guide_screen.dart';
import '../guide_whatsapp/whatsapp_guide_screen.dart';
import '../pick_conversation/pick_conversation_screen.dart';
import '../result/result_screen.dart';
import '../setup/setup_screen.dart';
import 'chat_session.dart';

/// After the analysing screen's minimum time, it stays this much longer so
/// the ring is seen at 100 % before the card appears.
const Duration analyzingSettle = Duration(milliseconds: 350);

const String whatsAppGuideTag = 'whatsapp-guide';
const String instagramGuideTag = 'instagram-guide';

/// [tag] marks a screen the flow returns to. It is kept in the route's
/// arguments, not as its name: on the website, Flutter writes every new route
/// name into the browser's history, and each such change makes the browser
/// ask the site for its icon again, a request after the file was picked.
Route<T> _page<T>(Widget child, {String? tag}) => MaterialPageRoute<T>(
  settings: RouteSettings(arguments: tag),
  builder: (_) => child,
);

/// The analysing screen fades in: it takes the place of the setup screen,
/// it is not the "next" one.
PageRouteBuilder<T> _fade<T>(Widget child) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 180),
  reverseTransitionDuration: const Duration(milliseconds: 120),
  pageBuilder: (_, _, _) => child,
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

bool _isGuideOrFirst(Route<dynamic> route) =>
    route.settings.arguments == whatsAppGuideTag ||
    route.settings.arguments == instagramGuideTag ||
    route.isFirst;

/// The quick inspection that follows picking or sharing a file. Its progress
/// is shown inside the pick button, not on a screen of its own.
class InspectProgress {
  /// Null when idle; otherwise the fraction of the file parsed so far.
  final ValueNotifier<double?> value = ValueNotifier(null);

  AnalysisRunner? _runner;
  bool _closed = false;

  bool get isBusy => value.value != null;

  /// The guide is gone: stop the inspection and free the chat.
  void close() {
    _closed = true;
    _runner?.cancel();
    _runner = null;
    value.dispose();
  }
}

/// The app's linear flow (docs/plan.md, section 2):
/// pick (or share) → inspect → setup → analyse → result.
abstract final class ChatFlow {
  static void openInstagramGuide(BuildContext context) {
    Navigator.of(context).push(
      _page<void>(
        const InstagramGuideScreen(onPickFiles: pickInstagramFiles),
        tag: instagramGuideTag,
      ),
    );
  }

  static void openWhatsAppGuide(BuildContext context) {
    Navigator.of(context).push(
      _page<void>(
        const WhatsAppGuideScreen(onPickFile: pickWhatsAppFile),
        tag: whatsAppGuideTag,
      ),
    );
  }

  /// A file shared from another app (Android share sheet). Whatever the app
  /// was showing is closed (an earlier chat is freed with its screens), then
  /// the WhatsApp guide opens and inspects the file like a picked one.
  static void receiveShare(NavigatorState navigator, IncomingShare share) {
    navigator.popUntil((route) => route.isFirst);
    final file = share.file;
    navigator.push(
      _page<void>(
        WhatsAppGuideScreen(
          onPickFile: pickWhatsAppFile,
          sharedFile: file,
          onSharedFile: inspectFile,
        ),
        tag: whatsAppGuideTag,
      ),
    );
    if (file == null) unawaited(_showError(navigator, ErrorKind.notAChat));
  }

  /// Opens the system picker, then [inspectFile]. [context] is the guide.
  static Future<void> pickWhatsAppFile(
    BuildContext context,
    InspectProgress progress,
  ) async {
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

    final PickedFile? file;
    try {
      file = await services.picker.pickChatFile();
    } on Exception {
      await _showError(navigator, ErrorKind.unexpected);
      return;
    }
    if (file == null || !context.mounted) return; // the user closed it
    await inspectFile(context, file, progress);
  }

  /// Inspects a picked or shared export in the background, with its progress
  /// in [progress], and opens the setup screen or the error screen that
  /// fits. [context] is the guide.
  ///
  /// The file's cache copy is deleted as soon as the inspection ends,
  /// whatever its outcome: by then the chat text is in the runner's memory.
  static Future<void> inspectFile(
    BuildContext context,
    PickedFile file,
    InspectProgress progress,
  ) async {
    final services = Services.of(context);
    final navigator = Navigator.of(context);
    if (progress._closed || progress.isBusy) {
      await services.picker.discard(file);
      return;
    }

    final runner = services.newRunner();
    progress._runner = runner;
    progress.value.value = 0;
    ErrorKind? error;
    try {
      final ChatInspection inspection;
      try {
        inspection = await runner.inspect(
          file,
          onProgress: (done, total) {
            if (!progress._closed && total > 0) {
              progress.value.value = (done / total).clamp(0.0, 1.0);
            }
          },
        );
      } finally {
        await services.picker.discard(file);
      }
      if (progress._closed) return;
      progress._runner = null;
      progress.value.value = null;
      final session = ChatSession(runner: runner, inspection: inspection);
      unawaited(
        navigator.push(
          _page<void>(SetupScreen(session: session, onSubmit: runAnalysis)),
        ),
      );
      return;
    } on AnalysisCancelled {
      return; // the guide was closed
    } on FlashbackException catch (e) {
      error = errorKindFor(e.code);
    } on Object {
      error = ErrorKind.unexpected;
    }
    runner.dispose();
    if (progress._closed) return;
    progress._runner = null;
    progress.value.value = null;
    final action = await _showError(navigator, error);
    if (action == ErrorAction.pickAgain && context.mounted) {
      await pickWhatsAppFile(context, progress);
    }
  }

  /// Opens the system picker for the parts of an Instagram export, then
  /// [openInstagramExport]. [context] is the Instagram guide.
  static Future<void> pickInstagramFiles(
    BuildContext context,
    InspectProgress progress,
  ) async {
    final services = Services.of(context);
    final navigator = Navigator.of(context);

    final List<PickedFile> files;
    try {
      files = await services.picker.pickZipFiles(
        // Copying a large file takes a while: show that it is being prepared.
        onPreparing: () {
          if (!progress._closed) progress.value.value ??= 0;
        },
      );
    } on Exception {
      if (progress._closed) return;
      progress.value.value = null;
      await _showError(navigator, ErrorKind.unexpected);
      return;
    }
    if (progress._closed || !context.mounted) {
      await _discardAll(services, files);
      return;
    }
    progress.value.value = null;
    if (files.isEmpty) return; // the user closed it
    await openInstagramExport(context, files, progress);
  }

  static Future<void> _discardAll(
    AppServices services,
    List<PickedFile> files,
  ) async {
    for (final file in files) {
      await services.picker.discard(file);
    }
  }

  /// Lists the conversations of the picked [parts] and opens the list, or the
  /// error screen that fits. [context] is the Instagram guide.
  ///
  /// The cache copies stay while the list is open, because another
  /// conversation may be chosen. They are deleted when the list is left, or
  /// at once when the export cannot be used.
  static Future<void> openInstagramExport(
    BuildContext context,
    List<PickedFile> parts,
    InspectProgress progress,
  ) async {
    final services = Services.of(context);
    final navigator = Navigator.of(context);
    final runner = services.newRunner();
    progress._runner = runner;
    progress.value.value = 0;

    Future<void> close() async {
      runner.dispose();
      await _discardAll(services, parts);
    }

    ErrorKind error;
    try {
      final list = await runner.openInstagram(
        parts,
        onProgress: (done, total) {
          if (!progress._closed && total > 0) {
            progress.value.value = (done / total).clamp(0.0, 1.0);
          }
        },
      );
      if (progress._closed || !context.mounted) return await close();
      progress._runner = null;
      progress.value.value = null;
      unawaited(
        navigator.push(
          _page<void>(
            PickConversationScreen(
              conversations: list,
              onClosed: () => unawaited(close()),
              onSelect: (list, conversation, report) async {
                final again = await _openConversation(
                  list,
                  runner,
                  conversation,
                  report,
                );
                // "Pick all the parts": leave the list and pick again.
                if (!again || !list.mounted) return;
                navigator.pop();
                if (context.mounted) {
                  await pickInstagramFiles(context, progress);
                }
              },
            ),
          ),
        ),
      );
      return;
    } on AnalysisCancelled {
      return await close(); // the guide was closed
    } on FlashbackException catch (e) {
      error = errorKindFor(e.code);
    } on Object {
      error = ErrorKind.unexpected;
    }
    await close();
    if (progress._closed) return;
    progress._runner = null;
    progress.value.value = null;
    final action = await _showError(navigator, error);
    if (action == ErrorAction.pickAgain && context.mounted) {
      await pickInstagramFiles(context, progress);
    }
  }

  /// Parses [conversation] and opens the setup screen, or the error screen
  /// that fits; afterwards the list is there again. [context] is the list.
  /// Completes with true when the user wants to pick the files again.
  static Future<bool> _openConversation(
    BuildContext context,
    AnalysisRunner runner,
    IgConversation conversation,
    void Function(double fraction) report,
  ) async {
    final navigator = Navigator.of(context);
    ErrorKind error;
    if (conversation.isGroup) {
      error = ErrorKind.group;
    } else if (conversation.isIncomplete) {
      error = ErrorKind.missingPart;
    } else {
      try {
        final inspection = await runner.selectConversation(
          conversation.id,
          onProgress: (done, total) {
            if (total > 0) report((done / total).clamp(0.0, 1.0));
          },
        );
        if (!context.mounted) return false;
        final session = ChatSession(
          runner: runner,
          inspection: inspection,
          ownsRunner: false,
        );
        unawaited(
          navigator.push(
            _page<void>(SetupScreen(session: session, onSubmit: runAnalysis)),
          ),
        );
        return false;
      } on AnalysisCancelled {
        return false; // the list was closed
      } on FlashbackException catch (e) {
        error = errorKindFor(e.code);
      } on Object {
        error = ErrorKind.unexpected;
      }
    }
    if (!context.mounted) return false;
    final action = await _showError(navigator, error);
    return action == ErrorAction.pickAgain;
  }

  /// Computes the stats for [choices] and opens the result. [context] is the
  /// setup screen.
  ///
  /// The analysing screen is shown once, here, for at least
  /// [analyzingMinimum]. A result already computed with the same period and
  /// word opens directly.
  static Future<void> runAnalysis(
    BuildContext context,
    ChatSession session,
    SetupChoices choices,
  ) async {
    final navigator = Navigator.of(context);

    final cached = session.cached(choices.period, choices.customWord);
    if (cached != null) {
      unawaited(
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
        ),
      );
      return;
    }

    final total = session.inspection.messages;
    final progress = ValueNotifier(
      AnalyzingProgress(AnalyzingStage.counting, total: total),
    );
    var cancelled = false;
    final minimum = Completer<void>();
    final minimumTimer = Timer(analyzingMinimum, minimum.complete);
    void cancel() {
      if (cancelled) return;
      cancelled = true;
      minimumTimer.cancel();
      // A cancelled runner cannot be used again, so go back to the guide.
      session.runner.cancel();
      navigator.popUntil(_isGuideOrFirst);
    }

    final screen = _fade<void>(
      AnalyzingScreen(progress: progress, onCancel: cancel),
    );
    unawaited(navigator.push(screen));
    // The notifier lives until the screen has finished leaving.
    unawaited(screen.completed.then((_) => progress.dispose()));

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
      await minimum.future;
      await Future<void>.delayed(analyzingSettle);
      if (cancelled) return;
      unawaited(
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
        ),
      );
      return;
    } on AnalysisCancelled {
      return; // already back on the guide
    } on FlashbackException catch (e) {
      error = errorKindFor(e.code);
    } on Object {
      error = ErrorKind.unexpected;
    } finally {
      minimumTimer.cancel();
    }
    if (cancelled) return;
    // The chat cannot be analysed: leave the setup screen too.
    navigator.popUntil(_isGuideOrFirst);
    await _showError(navigator, error);
  }

  /// Opens a sample chat that ships with the app: straight to the analysing
  /// screen, then the result. There is nothing to pick or to set up, but the
  /// file takes the same way as a picked one: the same runner (isolate or
  /// Web Worker), the same parser, the same stats. Nothing is precomputed.
  ///
  /// The analysing screen keeps its rules: at least [analyzingMinimum], and
  /// only real progress. Leaving the sample, by any way, takes `?demo=` out
  /// of the website's address.
  static Future<void> openDemo(
    NavigatorState navigator,
    AppServices services,
    DemoChat demo,
  ) async {
    // A second tap on a chip, before the analysing screen covers it.
    if (_openingDemo) return;
    _openingDemo = true;
    final runner = services.newRunner();
    final progress = ValueNotifier(
      const AnalyzingProgress(AnalyzingStage.opening),
    );
    var cancelled = false;
    var shown = true;
    final minimum = Completer<void>();
    final minimumTimer = Timer(analyzingMinimum, minimum.complete);

    void close() {
      runner.dispose();
      services.demoLink.clear();
    }

    void cancel() {
      if (cancelled) return;
      cancelled = true;
      minimumTimer.cancel();
      close();
      navigator.popUntil((route) => route.isFirst);
    }

    // Parsing fills the first half of the ring, counting the second.
    void report(AnalyzingStage stage, int done, int total) {
      if (cancelled || !shown || total <= 0) return;
      final counting = stage == AnalyzingStage.counting;
      progress.value = AnalyzingProgress(
        stage,
        done: counting ? (total + done) ~/ 2 : done,
        total: counting ? total : total * 2,
      );
    }

    final screen = _fade<void>(
      AnalyzingScreen(progress: progress, onCancel: cancel),
    );
    unawaited(navigator.push(screen));
    // The notifier lives until the screen has finished leaving.
    unawaited(
      screen.completed.then((_) {
        _openingDemo = false;
        shown = false;
        progress.dispose();
      }),
    );

    try {
      final file = PickedFile(
        name: demo.asset,
        bytes: await services.loadSample(demo.asset),
      );
      if (cancelled) return;
      void sorting(int done, int total) =>
          report(AnalyzingStage.sorting, done, total);
      final ChatInspection inspection;
      if (demo == DemoChat.instagram) {
        // The sample export holds one conversation.
        final list = await runner.openInstagram([file]);
        inspection = await runner.selectConversation(
          list.first.id,
          onProgress: sorting,
        );
      } else {
        inspection = await runner.inspect(file, onProgress: sorting);
      }
      final total = inspection.messages;
      report(AnalyzingStage.counting, 0, total);
      final result = await runner.analyze(
        period: Period.wholeChat,
        customWord: demoWord,
        onProgress: (done, _) => report(AnalyzingStage.counting, done, total),
      );
      report(AnalyzingStage.counting, total, total);
      await minimum.future;
      await Future<void>.delayed(analyzingSettle);
      if (cancelled) return;
      // Something else took the screen's place (a chat shared from another
      // app): the sample must not open over it.
      if (!screen.isActive) return close();
      final card = _page<void>(
        ResultScreen(
          view: ResultView(
            result: result,
            // The card shows them in the app's language.
            people: [
              for (final name in result.participants) Person(name, Gender.he),
            ],
            reveal: RevealMemory(),
            demo: true,
          ),
        ),
      );
      // The sample is freed when its card is left.
      unawaited(card.popped.then((_) => close()));
      unawaited(navigator.pushReplacement(card));
      return;
    } on AnalysisCancelled {
      return; // already back at the start
    } on Object {
      // A sample that cannot be opened is a fault of the app, not of a file.
    } finally {
      minimumTimer.cancel();
    }
    if (cancelled) return;
    // Another flow has taken the screen's place: leave it alone.
    if (!screen.isActive) return close();
    cancel();
    await _showError(navigator, ErrorKind.unexpected);
  }

  /// True from a tap on a sample until its analysing screen is gone.
  static bool _openingDemo = false;

  /// The browser cannot run the analysis worker (docs/design/16): the only
  /// way forward is to open the site in Safari or Chrome. The screen
  /// replaces everything; its button copies the page's address.
  static void showUnsupportedBrowser(NavigatorState navigator) {
    navigator.pushAndRemoveUntil(
      _page<void>(
        Builder(
          builder: (context) => PopScope(
            canPop: false,
            child: ErrorScreen(
              kind: ErrorKind.unsupportedBrowser,
              onAction: (_) async {
                final copied = AppLocalizations.of(context).linkCopied;
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(
                  ClipboardData(text: Uri.base.toString()),
                );
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(copied)));
              },
            ),
          ),
        ),
        tag: 'unsupported-browser',
      ),
      (_) => false,
    );
  }

  /// Shows an error screen and completes with the button the user chose.
  static Future<ErrorAction?> _showError(
    NavigatorState navigator,
    ErrorKind kind,
  ) {
    return navigator.push<ErrorAction>(
      _page<ErrorAction>(
        ErrorScreen(kind: kind, onAction: (action) => navigator.pop(action)),
      ),
    );
  }
}
