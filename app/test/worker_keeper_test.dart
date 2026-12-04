// The website keeps one analysis worker for the whole visit
// (lib/platform/runner/worker_keeper.dart). A worker here is a fake that
// records what was done to it; starting one stands for loading the worker's
// script, which is a request.
import 'package:flashback/platform/runner/worker_keeper.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeWorker {
  FakeWorker(this.id);
  final int id;
  int cleared = 0;
  bool stopped = false;
}

class Keeper {
  final List<FakeWorker> started = [];
  late final WorkerKeeper<FakeWorker> keeper = WorkerKeeper(
    start: () {
      final worker = FakeWorker(started.length + 1);
      started.add(worker);
      return worker;
    },
    stop: (w) => w.stopped = true,
    clear: (w) => w.cleared++,
  );
}

/// A chat that borrows the worker, like WebWorkerRunner.
class Chat {
  Chat(this.k);
  final Keeper k;
  int evicted = 0;
  bool running = false;

  FakeWorker take() => k.keeper.take(this, () {
    evicted++;
    leave();
  });

  void leave() => k.keeper.release(this, reusable: !running);
}

void main() {
  test('the start-up worker serves every chat in turn; none is started', () {
    final k = Keeper();
    final first = FakeWorker(0);
    k.keeper.keep(first);

    for (var i = 1; i <= 4; i++) {
      final chat = Chat(k);
      expect(chat.take(), same(first), reason: 'chat $i');
      expect(chat.take(), same(first), reason: 'chat $i, next step');
      chat.leave();
      expect(first.cleared, i, reason: 'chat $i is forgotten when it is left');
      expect(k.keeper.holder, isNull);
    }
    expect(k.started, isEmpty);
    expect(first.stopped, isFalse);
  });

  test('a worker started for the first chat is kept for the next ones', () {
    final k = Keeper();
    final a = Chat(k);
    final worker = a.take();
    expect(k.started, [worker]);
    a.leave();
    final b = Chat(k);
    expect(b.take(), same(worker));
    b.leave();
    expect(k.started, hasLength(1));
    expect(worker.cleared, 2);
  });

  test('leaving while a step runs stops the worker; the next chat starts '
      'one new worker, then keeps it', () {
    final k = Keeper();
    final first = FakeWorker(0);
    k.keeper.keep(first);

    final cancelled = Chat(k)..running = true;
    cancelled.take();
    cancelled.leave();
    expect(first.stopped, isTrue);
    expect(first.cleared, 0, reason: 'a stopped worker is not reused');
    expect(k.keeper.worker, isNull);

    final next = Chat(k);
    final second = next.take();
    expect(k.started, [second]);
    next.leave();
    final after = Chat(k);
    expect(after.take(), same(second));
    after.leave();
    expect(k.started, hasLength(1));
    expect(second.cleared, 2);
  });

  test('a failed worker (released as not reusable) is never lent again', () {
    final k = Keeper();
    final chat = Chat(k);
    final broken = chat.take();
    k.keeper.release(chat, reusable: false);
    expect(broken.stopped, isTrue);
    final next = Chat(k);
    expect(next.take(), isNot(same(broken)));
  });

  test('a new chat ends the one that still holds the worker', () {
    final k = Keeper();
    final first = FakeWorker(0);
    k.keeper.keep(first);

    final old = Chat(k);
    old.take();
    final fresh = Chat(k);
    expect(fresh.take(), same(first), reason: 'it was idle: reused');
    expect(old.evicted, 1);
    expect(first.cleared, 1, reason: 'the old chat was forgotten first');
    expect(k.keeper.holder, same(fresh));

    // The old chat leaving later does not touch the new chat's worker.
    old.leave();
    expect(first.cleared, 1);
    expect(k.keeper.holder, same(fresh));

    // A busy holder is cut off: its worker is stopped.
    final busy = Chat(k)..running = true;
    final third = busy.take();
    expect(fresh.evicted, 1);
    final last = Chat(k);
    final worker = last.take();
    expect(third.stopped, isTrue);
    expect(worker, isNot(same(third)));
    expect(busy.evicted, 1);
  });

  test('a holder that does not let go when asked is cut off', () {
    final k = Keeper();
    final first = FakeWorker(0);
    k.keeper.keep(first);
    k.keeper.take(Object(), () {}); // ignores the request
    final next = Object();
    final worker = k.keeper.take(next, () {});
    expect(first.stopped, isTrue);
    expect(worker, isNot(same(first)));
    expect(k.keeper.holder, same(next));
  });

  test('a release by someone without the worker is ignored', () {
    final k = Keeper();
    final first = FakeWorker(0);
    k.keeper.keep(first);
    final chat = Chat(k);
    chat.take();
    k.keeper.release(Object(), reusable: false);
    k.keeper.release(Object(), reusable: true);
    expect(first.stopped, isFalse);
    expect(first.cleared, 0);
    expect(k.keeper.holder, same(chat));
  });

  test('a start-up worker that arrives after a chat started one is stopped', () {
    final k = Keeper();
    final chat = Chat(k);
    final started = chat.take();
    final slow = FakeWorker(0);
    k.keeper.keep(slow);
    expect(slow.stopped, isTrue);
    expect(k.keeper.worker, same(started));
    // Keeping the same worker twice changes nothing.
    k.keeper.keep(started);
    expect(started.stopped, isFalse);
  });
}
