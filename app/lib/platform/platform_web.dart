import 'demo_link_web.dart';
import 'language/language_store_web.dart';
import 'picker/picker_web.dart';
import 'runner/runner_web.dart';
import 'services.dart';
import 'share/card_sharer_web.dart';

/// The website: the browser's file picker, one Web Worker per chat, and the
/// Web Share API (or a download). A worker is started at once; if it does
/// not report ready within 5 seconds the app shows "open in Safari or
/// Chrome" (docs/plan.md, 9.2).
AppServices createPlatformServices() {
  final pool = WorkerPool();
  return AppServices(
    picker: const WebFilePicker(),
    newRunner: () => WebWorkerRunner(pool),
    sharer: WebCardSharer(),
    openUrl: openInBrowser,
    analysisReady: pool.check,
    language: const WebLanguageStore(),
    wideLayouts: true,
    demoLink: const WebDemoLink(),
  );
}
