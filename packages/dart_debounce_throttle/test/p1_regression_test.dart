import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:dart_debounce_throttle/src/rate_limiter_stores/redis_store.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  group('Throttler', () {
    test('resetOnError with onError allows an immediate retry', () {
      final errors = <Object>[];
      final throttler = Throttler(
        duration: _ms * 100,
        resetOnError: true,
        onError: (e, _) => errors.add(e),
      );
      addTearDown(throttler.dispose);
      var retried = false;

      throttler.call(() => throw StateError('first'));
      expect(throttler.isThrottled, isFalse);
      throttler.call(() => retried = true);

      expect(errors, hasLength(1));
      expect(retried, isTrue);
    });
  });

  group('Debouncer', () {
    test('keeps a call made from inside its own callback', () {
      fakeAsync((async) {
        final debouncer = Debouncer(duration: _ms * 50);
        final log = <String>[];

        debouncer.call(() {
          log.add('outer');
          debouncer.call(() => log.add('inner'));
        });
        async.elapse(_ms * 50);
        expect(log, ['outer']);
        async.elapse(_ms * 50);
        expect(log, ['outer', 'inner']);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('fires the trailing edge even when both calls share a timestamp', () {
      fakeAsync((async) {
        for (var i = 0; i < 200; i++) {
          final debouncer = Debouncer(duration: _ms * 50, leading: true);
          final log = <int>[];
          debouncer.call(() => log.add(1));
          debouncer.call(() => log.add(2));
          async.elapse(_ms * 60);
          expect(log, [1, 2]);
        }
      });
    });

    test('reports an unhandled error through the global logger', () {
      addTearDown(DebounceThrottleConfig.reset);
      final levels = <LogLevel>[];
      DebounceThrottleConfig.init(
        logLevel: LogLevel.error,
        logHandler: (level, _, __, ___) => levels.add(level),
      );
      fakeAsync((async) {
        Debouncer(duration: _ms).call(() => throw StateError('boom'));
        async.elapse(_ms * 2);
      });
      expect(levels, [LogLevel.error]);
    });
  });

  test('ThrottleDebouncer recovers after its trailing callback throws', () {
    final errors = <Object>[];
    runZonedGuarded(() {
      fakeAsync((async) {
        final limiter = ThrottleDebouncer(duration: _ms * 50);
        var calls = 0;

        limiter.call(() {});
        limiter.call(() => throw StateError('trailing'));
        try {
          async.elapse(_ms * 50);
        } on StateError catch (e) {
          errors.add(e);
        }
        async.elapse(_ms * 50);
        limiter.call(() => calls++);

        expect(calls, 1);
        limiter.dispose();
      });
    }, (e, _) => errors.add(e));
    expect(errors, hasLength(1), reason: 'the error is still visible');
  });

  group('AsyncDebouncer', () {
    testVirtual('a superseded failure does not cancel the newer call', () {
      fakeAsync((async) {
        final debouncer = AsyncDebouncer(
          duration: _ms * 50,
          resetOnError: true,
        );
        DebounceResult<int>? first;
        DebounceResult<int>? second;

        debouncer.callWithResult<int>(() async {
          await Future<void>.delayed(_ms * 60);
          throw StateError('old request');
        }).then((r) => first = r);
        async.elapse(_ms * 80);
        debouncer.callWithResult(() async => 7).then((r) => second = r);
        async.elapse(_ms * 100);

        expect(first?.isCancelled, isTrue);
        expect(second?.value, 7);
      });
    });

    testVirtual('isExecuting covers the time after the delay', () {
      fakeAsync((async) {
        final debouncer = AsyncDebouncer(duration: _ms * 50);
        debouncer.call(() => Future<void>.delayed(_ms * 100));
        expect(debouncer.isExecuting, isFalse);
        async.elapse(_ms * 60);
        expect(debouncer.isPending, isFalse);
        expect(debouncer.isExecuting, isTrue);
        async.elapse(_ms * 100);
        expect(debouncer.isExecuting, isFalse);
      });
    });
  });

  group('AsyncThrottler', () {
    test('unlocks when maxDuration is null', () async {
      final throttler = AsyncThrottler()..maxDuration = null;
      var runs = 0;
      await throttler.call(() async => runs++);
      await throttler.call(() async => runs++);
      expect(runs, 2);
      expect(throttler.isLocked, isFalse);
    });

    testVirtual('a call that outlived its timeout does not free a newer lock',
        () {
      fakeAsync((async) {
        final throttler = AsyncThrottler(maxDuration: _ms * 50);
        throttler.call(() => Future<void>.delayed(_ms * 80));
        async.elapse(_ms * 60);
        expect(throttler.isLocked, isFalse);

        throttler.call(() => Future<void>.delayed(_ms * 40));
        async.elapse(_ms * 30); // the first call ends here
        expect(throttler.isLocked, isTrue);
        async.elapse(_ms * 20);
        expect(throttler.isLocked, isFalse);
      });
    });
  });

  group('ConcurrentAsyncThrottler with a hung call', () {
    for (final mode in [ConcurrencyMode.enqueue, ConcurrencyMode.keepLatest]) {
      test('${mode.name} moves on after an explicit maxDuration', () {
        fakeAsync((async) {
          final throttler = ConcurrentAsyncThrottler(
            mode: mode,
            maxDuration: _ms * 50,
          );
          ThrottlerResult? next;
          throttler.call(() => Completer<void>().future);
          throttler.call(() async {}).then((r) => next = r);
          async.elapse(_ms * 40);
          expect(next, isNull);
          async.elapse(_ms * 20);
          expect(next?.isExecuted, isTrue);
          expect(throttler.hasPendingCalls, isFalse);
          expect(async.pendingTimers, isEmpty);
        });
      });

      testVirtual('${mode.name} never overlaps calls without one', () {
        fakeAsync((async) {
          final throttler = ConcurrentAsyncThrottler(mode: mode);
          var active = 0;
          var peak = 0;
          Future<void> slow() async {
            active++;
            if (active > peak) peak = active;
            await Future<void>.delayed(const Duration(seconds: 40));
            active--;
          }

          throttler.call(slow);
          throttler.call(slow);
          async.elapse(const Duration(minutes: 2));
          expect(peak, 1);
          expect(active, 0);
        });
      });

      test('${mode.name} leaves no timer behind after dispose', () {
        fakeAsync((async) {
          final throttler = ConcurrentAsyncThrottler(
            mode: mode,
            maxDuration: const Duration(seconds: 5),
          );
          throttler.call(() => Completer<void>().future);
          throttler.dispose();
          expect(async.pendingTimers, isEmpty);
        });
      });
    }
  });

  group('BatchThrottler.maxWait', () {
    test('flushes under steady traffic', () {
      fakeAsync((async) {
        final sizes = <int>[];
        final batcher = BatchThrottler(
          duration: _ms * 40,
          maxWait: _ms * 100,
          onBatchExecute: (actions) => sizes.add(actions.length),
        );
        for (var i = 0; i < 60; i++) {
          batcher.call(() {});
          async.elapse(_ms * 5);
        }
        async.elapse(_ms * 100);

        expect(sizes.length, greaterThanOrEqualTo(3));
        expect(sizes.reduce((a, b) => a + b), 60, reason: 'nothing lost');
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('flush, clear and dispose stop the wait timer', () {
      fakeAsync((async) {
        final batcher = BatchThrottler(
          duration: _ms * 40,
          maxWait: _ms * 100,
          onBatchExecute: (_) {},
        );
        for (final stop in [batcher.flush, batcher.clear, batcher.dispose]) {
          batcher.call(() {});
          stop();
          expect(async.pendingTimers, isEmpty);
        }
      });
    });
  });

  group('Stream extensions', () {
    test('debounce emits the last value when the source closes', () async {
      expect(
        await Stream.fromIterable([1, 2, 3]).debounce(_ms * 50).toList(),
        [3],
      );
    });

    test('debounce on an empty stream just closes', () async {
      expect(await const Stream<int>.empty().debounce(_ms).toList(), isEmpty);
    });

    test('throttle works again after a broadcast re-listen', () {
      fakeAsync((async) {
        final source = StreamController<int>.broadcast();
        final throttled = source.stream.throttle(_ms * 100);
        final log = <int>[];

        final first = throttled.listen(log.add);
        source.add(1);
        async.flushMicrotasks();
        first.cancel();
        throttled.listen(log.add);
        source.add(2);
        async.flushMicrotasks();

        expect(log, [1, 2]);
      });
    });
  });

  group('DebounceThrottleConfig.init', () {
    tearDown(DebounceThrottleConfig.reset);

    test('null TTL disables auto-cleanup', () {
      DebounceThrottleConfig.init(limiterAutoCleanupTTL: null);
      expect(DebounceThrottleConfig.config.limiterAutoCleanupTTL, isNull);
    });

    test('omitting the TTL keeps the current value', () {
      DebounceThrottleConfig.init(limiterAutoCleanupTTL: _ms * 7);
      DebounceThrottleConfig.init(enableDebugLog: false);
      expect(DebounceThrottleConfig.config.limiterAutoCleanupTTL, _ms * 7);
    });
  });

  test('negative token counts are rejected', () async {
    final limiter = RateLimiter(maxTokens: 1);
    expect(() => limiter.tryAcquire(-1), throwsRangeError);
    final distributed = DistributedRateLimiter(
      key: 'k',
      store: AsyncInMemoryRateLimiterStore(),
      maxTokens: 1,
    );
    await expectLater(distributed.tryAcquire(-1), throwsRangeError);
  });

  group('storage errors', () {
    final stores = <String, AsyncRateLimiterStore Function(_OnError?)>{
      'Redis': (f) => RedisRateLimiterStore(redis: _DeadClient(), onError: f),
      'Memcached': (f) =>
          MemcachedRateLimiterStore(client: _DeadClient(), onError: f),
    };
    for (final MapEntry(key: name, value: create) in stores.entries) {
      test('$name fails open but reports every failure', () async {
        final errors = <Object>[];
        final limiter = DistributedRateLimiter(
          key: 'k',
          store: create((e, _) => errors.add(e)),
          maxTokens: 1,
        );
        expect(await limiter.tryAcquire(), isTrue);
        await limiter.dispose();
        expect(errors, hasLength(3)); // read, write, delete
      });

      test('$name fails closed if onError throws', () async {
        final limiter = DistributedRateLimiter(
          key: 'k',
          store: create((e, s) => Error.throwWithStackTrace(e, s)),
          maxTokens: 1,
        );
        await expectLater(limiter.tryAcquire(), throwsStateError);
      });
    }
  });

  test('useEpochTime: false no longer switches rate limiting off', () async {
    final limiter = DistributedRateLimiter(
      key: 'epoch',
      store: AsyncInMemoryRateLimiterStore(),
      maxTokens: 1,
      refillInterval: const Duration(hours: 1),
      // ignore: deprecated_member_use_from_same_package
      useEpochTime: false,
    );
    expect(await limiter.tryAcquire(), isTrue);
    expect(await limiter.tryAcquire(), isFalse);
  });
}

typedef _OnError = void Function(Object error, StackTrace stackTrace);

/// A client whose every command fails, like a server that is down.
class _DeadClient {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.error(StateError('connection refused'));
}
