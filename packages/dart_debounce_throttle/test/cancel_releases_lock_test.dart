import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

void main() {
  const long = Duration(minutes: 1);

  group('cancel() must not leave a limiter permanently locked', () {
    test('Throttler accepts the next call after cancel()', () {
      final throttler = Throttler(duration: long);
      addTearDown(throttler.dispose);
      var calls = 0;

      throttler.call(() => calls++);
      throttler.call(() => calls++);
      expect(calls, 1, reason: 'still throttled before cancel()');

      throttler.cancel();
      expect(throttler.isThrottled, isFalse);
      expect(throttler.isPending, isFalse);

      throttler.call(() => calls++);
      expect(calls, 2);
      expect(throttler.isThrottled, isTrue, reason: 'a new window started');
    });

    test('ThrottleDebouncer accepts the next call after cancel()', () {
      final limiter = ThrottleDebouncer(duration: long);
      addTearDown(limiter.dispose);
      var calls = 0;

      limiter.call(() => calls++);
      limiter.cancel();
      limiter.call(() => calls++);

      expect(calls, 2);
    });

    testVirtual('ThrottleDebouncer drops the pending trailing call on cancel()',
        () async {
      final limiter = ThrottleDebouncer(
        duration: const Duration(milliseconds: 20),
      );
      addTearDown(limiter.dispose);
      final log = <String>[];

      limiter.call(() => log.add('leading 1'));
      limiter.call(() => log.add('stale trailing'));
      limiter.cancel();
      limiter.call(() => log.add('leading 2'));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(log, ['leading 1', 'leading 2']);
    });

    test('leading Debouncer fires its leading edge again after cancel()', () {
      final debouncer = Debouncer(
        duration: long,
        leading: true,
        trailing: false,
      );
      addTearDown(debouncer.dispose);
      var calls = 0;

      debouncer.call(() => calls++);
      debouncer.cancel();
      debouncer.call(() => calls++);

      expect(calls, 2);
    });
  });
}
