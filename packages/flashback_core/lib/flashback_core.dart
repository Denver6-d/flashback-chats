/// Pure-Dart core of Flashback Chats: parsers, normalized message model and
/// stats engine, shared by the Android app and the web worker.
///
/// Rules for this package (see docs/plan.md):
/// - no Flutter imports, no `dart:io`, no `dart:html` / `package:web`, no `dart:ui`;
/// - no network code of any kind.
library;

/// Version of the core analysis logic.
const String flashbackCoreVersion = '0.0.1';
