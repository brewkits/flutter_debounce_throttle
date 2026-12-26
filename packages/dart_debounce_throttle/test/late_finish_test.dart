import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

const _ms = Duration(milliseconds: 1);

/// A call that outlives an explicit maxDuration, and ends while the call that
/// replaced it is still running.
void main() {
  for (final mode in [ConcurrencyMode.enqueue, ConcurrencyMode.keepLatest]) {
    test('${mode.name}: a late finish neither drops nor misreports a call', () {
      fakeAsync((async) {
        final throttler =
            ConcurrentAsyncThrottler(mode: mode, maxDuration: _ms * 50);
        final log = <String>[];
        final results = <String, ThrottlerResult>{};
        void start(String name, int duration) => throttler.call(() async {
              log.add('$name+');
              await Future<void>.delayed(_ms * duration);
              log.add('$name-');
            }).then((r) => results[name] = r);

        start('A', 80); // unlocked at 50, ends at 80
        async.elapse(_ms * 10);
        start('B', 45); // starts at 50, ends at 95
        async.elapse(_ms * 50);
        start('C', 10); // waits for B, not for the end of A
        async.elapse(_ms * 200);

        expect(log, ['A+', 'B+', 'A-', 'B-', 'C+', 'C-']);
        expect(results.values.map((r) => r.isExecuted), [true, true, true]);
        expect(throttler.isLocked, isFalse);
        expect(throttler.hasPendingCalls, isFalse);
        expect(async.pendingTimers, isEmpty);
      });
    });
  }

  // Without an explicit maxDuration. AsyncThrottler unlocks after 15 seconds by
  // default, which keepLatest is subject to and the queue is not.
  for (final (mode, expectedPeak) in [
    (ConcurrencyMode.enqueue, 1),
    (ConcurrencyMode.keepLatest, 2),
  ]) {
    test('${mode.name}: a call arriving after the default timeout', () {
      fakeAsync((async) {
        const s = Duration(seconds: 1);
        final throttler = ConcurrentAsyncThrottler(mode: mode);
        var active = 0, peak = 0, runs = 0;
        Future<void> slow() async {
          runs++;
          if (++active > peak) peak = active;
          await Future<void>.delayed(s * 40);
          active--;
        }

        throttler.call(slow);
        async.elapse(s * 20);
        throttler.call(slow);
        async.elapse(s * 200);
        expect((runs, active, peak), (2, 0, expectedPeak));
      });
    });
  }

  test('AsyncThrottler: a late error does not free the lock of a newer call',
      () {
    fakeAsync((async) {
      final throttler = AsyncThrottler(
        maxDuration: _ms * 50,
        resetOnError: true,
        onError: (_, __) {},
      );
      throttler.call(() async {
        await Future<void>.delayed(_ms * 80);
        throw StateError('late');
      }).ignore();
      async.elapse(_ms * 60);
      throttler.call(() => Future<void>.delayed(_ms * 40));
      async.elapse(_ms * 30); // the first call has failed by now
      expect(throttler.isLocked, isTrue);
      async.elapse(_ms * 20);
      expect(throttler.isLocked, isFalse);
    });
  });
}
