// What the async limiters report about each call (3.0.0).

import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  group('AsyncThrottler', () {
    testVirtual('reports executed and dropped calls', () async {
      final throttler = AsyncThrottler();
      final first = throttler.call(() => Future<void>.delayed(_ms * 50));
      final second = await throttler.call(() async {});
      expect(second.isDropped, isTrue);
      expect((await first).isExecuted, isTrue);
      expect((await throttler.call(() async {})).isExecuted, isTrue);
    });

    testVirtual('reports a call that outlived maxDuration as executed',
        () async {
      final throttler = AsyncThrottler(maxDuration: _ms * 10);
      final slow = throttler.call(() => Future<void>.delayed(_ms * 50));
      expect((await slow).isExecuted, isTrue);
    });

    test('reports executed when disabled', () async {
      final throttler = AsyncThrottler(enabled: false);
      expect((await throttler.call(() async {})).isExecuted, isTrue);
    });

    test('an error completes the future with that error', () async {
      final throttler = AsyncThrottler();
      await expectLater(
        throttler.call(() async => throw StateError('x')),
        throwsStateError,
      );
      expect(throttler.isLocked, isFalse);
    });
  });

  group('AsyncDebouncer', () {
    testVirtual('tells null from cancelled', () async {
      final debouncer = AsyncDebouncer(duration: _ms * 10);
      final old = debouncer.call<int?>(() async => 1);
      final fresh = debouncer.call<int?>(() async => null);
      expect((await old).isCancelled, isTrue);
      final result = await fresh;
      expect(result.isSuccess, isTrue);
      expect(result.value, isNull);
    });

    testVirtual('callWithResult is still available as an alias', () async {
      final debouncer = AsyncDebouncer(duration: _ms * 10);
      // ignore: deprecated_member_use_from_same_package
      expect((await debouncer.callWithResult(() async => 1)).value, 1);
    });

    test('when() passes a non-null value for a non-null type', () {
      const result = DebounceResult.success('abc');
      final length = result.when(
        onSuccess: (value) => value.length,
        onCancelled: () => 0,
      );
      expect(length, 3);
    });
  });
}
