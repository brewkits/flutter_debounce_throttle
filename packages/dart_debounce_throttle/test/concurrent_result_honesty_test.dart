import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:test/test.dart';

const _hangGuard = Timeout(Duration(seconds: 5));

void main() {
  group('enqueue after reset()/restart', () {
    test('never reports executed for a call that did not run', () async {
      final throttler = ConcurrentAsyncThrottler(mode: ConcurrencyMode.enqueue);
      addTearDown(throttler.dispose);
      final gateA = Completer<void>();
      final gateB = Completer<void>();
      final log = <String>[];

      final a = throttler.call(() => gateA.future);
      throttler.reset();

      final b = throttler.call(() async {
        log.add('B start');
        await gateB.future;
        log.add('B end');
      });
      final c = throttler.call(() async => log.add('C'));

      // The pre-reset item finishes while B is running. Its queue loop must
      // stop instead of consuming C.
      gateA.complete();
      expect((await a).isExecuted, isTrue);
      await pumpEventQueue();
      expect(log, ['B start']);
      expect(throttler.queueSize, 1);

      gateB.complete();
      expect((await b).isExecuted, isTrue);
      expect((await c).isExecuted, isTrue);
      expect(log, ['B start', 'B end', 'C'], reason: 'FIFO, one at a time');
      await pumpEventQueue();
      expect(throttler.hasPendingCalls, isFalse);
    }, timeout: _hangGuard);

    test('reset() still completes waiting calls as dropped', () async {
      final throttler = ConcurrentAsyncThrottler(mode: ConcurrencyMode.enqueue);
      addTearDown(throttler.dispose);
      final gate = Completer<void>();
      var ran = false;

      final running = throttler.call(() => gate.future);
      final waiting = throttler.call(() async => ran = true);
      throttler.reset();

      expect((await waiting).isDropped, isTrue);
      gate.complete();
      await running;
      expect(ran, isFalse);
    }, timeout: _hangGuard);
  });

  group('keepLatest error routing', () {
    test('a failing pending call rejects its own future only', () async {
      final throttler =
          ConcurrentAsyncThrottler(mode: ConcurrencyMode.keepLatest);
      addTearDown(throttler.dispose);
      final gate = Completer<void>();

      final a = throttler.call(() => gate.future);
      final b = throttler.call(() async => throw StateError('B failed'));
      final bExpectation = expectLater(b, throwsStateError);
      gate.complete();

      expect((await a).isExecuted, isTrue);
      await bExpectation;
      expect(throttler.hasPendingCalls, isFalse);
    }, timeout: _hangGuard);

    test('a failing first call does not stop the pending one', () async {
      final throttler =
          ConcurrentAsyncThrottler(mode: ConcurrencyMode.keepLatest);
      addTearDown(throttler.dispose);
      final gate = Completer<void>();
      var bRan = false;

      final a = throttler.call(() => gate.future);
      final aExpectation = expectLater(a, throwsStateError);
      final b = throttler.call(() async => bRan = true);
      gate.completeError(StateError('A failed'));

      await aExpectation;
      expect((await b).isExecuted, isTrue);
      expect(bRan, isTrue);
    }, timeout: _hangGuard);

    test('the first future does not wait for the pending call', () async {
      final throttler =
          ConcurrentAsyncThrottler(mode: ConcurrencyMode.keepLatest);
      addTearDown(throttler.dispose);
      final gateA = Completer<void>();
      final gateB = Completer<void>();
      var bDone = false;

      final a = throttler.call(() => gateA.future);
      final b = throttler.call(() => gateB.future);
      unawaited(b.then((_) => bDone = true));
      gateA.complete();

      expect((await a).isExecuted, isTrue);
      expect(bDone, isFalse);
      expect(throttler.isLocked, isTrue, reason: 'pending call took over');

      gateB.complete();
      expect((await b).isExecuted, isTrue);
    }, timeout: _hangGuard);
  });
}
