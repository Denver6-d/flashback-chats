/// Messages between the page and the analysis worker (docs/plan.md, 3.5).
///
/// Page → worker: a JS object `{t: 'inspect', file: File}` (WhatsApp) or
/// `{t: 'openInstagram', files: [File, …]}` — a File is passed by reference,
/// its bytes are never copied to the page — or a JSON string
/// `{"t": "select", "id": ...}` or
/// `{"t": "analyze", "period": ..., "word": ...}` or `{"t": "reset"}`.
///
/// The page keeps one worker for its whole visit and uses it for every chat
/// in turn. When a chat is left, the page sends `reset`: the worker forgets
/// that chat and its files, and answers nothing.
///
/// Worker → page: JSON strings. Only names, counts and dates cross: chat
/// text never leaves the worker.
library;

abstract final class WorkerMessage {
  /// Worker → page, once, as soon as the worker runs.
  static const String ready = 'ready';
  static const String progress = 'progress';
  static const String inspected = 'inspected';
  static const String conversations = 'conversations';
  static const String result = 'result';
  static const String error = 'error';

  /// Page → worker.
  static const String inspect = 'inspect';
  static const String openInstagram = 'openInstagram';
  static const String select = 'select';
  static const String analyze = 'analyze';

  /// Page → worker, between two chats: forget the last one.
  static const String reset = 'reset';
}

/// The worker script, next to index.html.
const String workerScriptUrl = 'flashback_worker.js';

/// The page shows "open in Safari or Chrome" when the worker has not said
/// [WorkerMessage.ready] within this time (docs/plan.md, 9.2).
const Duration workerReadyTimeout = Duration(seconds: 5);
