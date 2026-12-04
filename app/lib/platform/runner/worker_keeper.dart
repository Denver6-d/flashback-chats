/// Keeps the website's one analysis worker for the whole visit and lends it
/// to one chat at a time (docs/plan.md, 9.2).
///
/// Starting a worker loads its script from the site, which is a request. So
/// the worker started by the start-up check is kept and used for every chat
/// in turn, picked files and samples alike. A new one is started only after
/// the last one was stopped: it crashed, or a step that was still running
/// was cancelled (a running step cannot be stopped half-way, so the worker
/// is ended).
///
/// When a chat gives the worker back, [clear] tells the worker to forget
/// that chat: no chat data stays in it between two chats.
///
/// [W] is the browser's Worker on the website. Tests use a fake, so this file
/// must not import anything from the browser.
class WorkerKeeper<W extends Object> {
  WorkerKeeper({required this.start, required this.stop, required this.clear});

  /// Starts a worker. This loads the worker's script: one request.
  final W Function() start;

  /// Ends a worker for good.
  final void Function(W worker) stop;

  /// Detaches the last chat's listeners and tells the worker to forget that
  /// chat.
  final void Function(W worker) clear;

  W? _worker;
  Object? _holder;
  void Function()? _evict;

  /// The kept worker, if there is one. For tests.
  W? get worker => _worker;

  /// The chat that has the worker now, if any. For tests.
  Object? get holder => _holder;

  /// Keeps [worker], the one the start-up check started, for the first chat.
  /// If a chat already started another one, [worker] is not needed.
  void keep(W worker) {
    if (_worker == null) {
      _worker = worker;
    } else if (!identical(_worker, worker)) {
      stop(worker);
    }
  }

  /// The worker for [holder]: the kept one, or a new one if none is kept.
  ///
  /// If another chat still has it, that chat is ended first by calling the
  /// [onEvict] it gave (it cancels, which releases the worker).
  W take(Object holder, void Function() onEvict) {
    final previous = _evict;
    if (_holder != null && !identical(_holder, holder) && previous != null) {
      previous();
      // A chat that did not let go is cut off: its worker may be busy.
      if (_holder != null) _end();
    }
    _holder = holder;
    _evict = onEvict;
    return _worker ??= start();
  }

  /// [holder] is done with the worker. Ignored if [holder] does not have it.
  ///
  /// [reusable]: the worker is idle and well. It forgets the chat ([clear])
  /// and stays for the next one. Otherwise (a step is still running, or the
  /// worker failed) it is stopped, and the next chat starts a new one.
  void release(Object holder, {required bool reusable}) {
    if (!identical(_holder, holder)) return;
    if (!reusable) {
      _end();
      return;
    }
    _holder = null;
    _evict = null;
    final worker = _worker;
    if (worker != null) clear(worker);
  }

  void _end() {
    _holder = null;
    _evict = null;
    final worker = _worker;
    _worker = null;
    if (worker != null) stop(worker);
  }
}
