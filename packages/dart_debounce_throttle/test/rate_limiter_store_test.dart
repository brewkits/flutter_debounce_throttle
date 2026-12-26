// Tests for RateLimiterStore, DistributedRateLimiter, and storage implementations.

import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

void main() {
  group('RateLimitRequest.apply', () {
    final now = DateTime.fromMicrosecondsSinceEpoch(5000000);
    RateLimitRequest take(int tokens) => RateLimitRequest(
          key: 'k',
          tokens: tokens,
          maxTokens: 10,
          refillRate: 2,
          refillInterval: const Duration(seconds: 1),
        );
    RateLimiterState state(double tokens, {int secondsAgo = 0}) =>
        RateLimiterState(
          tokens: tokens,
          lastRefillMicroseconds: 5000000 - secondsAgo * 1000000,
        );

    // current state, tokens to take, taken?, tokens left
    for (final (current, tokens, acquired, left) in [
      (null, 1, true, 9.0), // a new bucket is full
      (null, 11, false, 10.0), // more than the bucket can hold
      (state(3), 3, true, 0.0),
      (state(2.9), 3, false, 2.9), // no partial take
      (state(0, secondsAgo: 2), 1, true, 3.0), // 2 tokens per second
      (state(9, secondsAgo: 60), 0, true, 10.0), // never above maxTokens
      (state(2, secondsAgo: -60), 1, true, 1.0), // clock set back
    ]) {
      test('$current, take $tokens', () {
        final (next, result) = take(tokens).apply(current, now: now);
        expect(result.acquired, acquired);
        expect(result.remainingTokens, closeTo(left, 1e-9));
        expect(next.tokens, result.remainingTokens);
        expect(next.lastRefillMicroseconds, 5000000);
      });
    }

    test('toString shows the values', () {
      expect('${state(8.2)}', contains('8.2'));
      expect(
        '${const RateLimitResult(acquired: true, remainingTokens: 4)}',
        allOf(contains('true'), contains('4')),
      );
    });
  });

  test('AsyncInMemoryRateLimiterStore: clearState and clearAll', () async {
    final store = AsyncInMemoryRateLimiterStore();
    DistributedRateLimiter limiter(String key) => DistributedRateLimiter(
          key: key,
          store: store,
          maxTokens: 1,
          refillInterval: const Duration(hours: 1),
        );
    for (final key in ['a', 'b', 'c']) {
      expect(await limiter(key).tryAcquire(), isTrue);
    }
    expect(await limiter('peek').availableTokens, 1);
    expect((store.keyCount, store.containsKey('peek')), (3, false));

    await store.clearState('a');
    expect(await limiter('a').canAcquire, isTrue);
    expect(await limiter('b').canAcquire, isFalse);
    await store.clearAll();
    expect(store.keyCount, 0);
  });

  group('storage failures', () {
    DistributedRateLimiter limiter(
      Future<RateLimitResult> Function() answer, {
      StoreFailurePolicy? policy,
      Duration? timeout = const Duration(milliseconds: 50),
      List<Object>? errors,
    }) =>
        DistributedRateLimiter(
          key: 'k',
          store: _StubStore(answer),
          maxTokens: 5,
          onStoreFailure: policy ?? StoreFailurePolicy.allow,
          storeTimeout: timeout,
          onError: errors == null ? null : (e, _) => errors.add(e),
        );
    Future<RateLimitResult> down() async => throw StateError('down');
    Future<RateLimitResult> hangs() => Completer<RateLimitResult>().future;

    for (final (name, answer, error) in [
      ('error', down, isStateError),
      ('no answer', hangs, isA<TimeoutException>()),
    ]) {
      testVirtual('$name: allowed by default, and reported', () async {
        final errors = <Object>[];
        final l = limiter(answer, errors: errors);
        expect(await l.tryAcquire(), isTrue);
        expect(await l.availableTokens, 5);
        expect(await l.timeUntilNextToken, Duration.zero);
        expect(errors, [error, error, error]);
      });

      testVirtual('$name: rejected with StoreFailurePolicy.deny', () async {
        final l = limiter(answer, policy: StoreFailurePolicy.deny);
        expect(await l.tryAcquire(), isFalse);
        expect(await l.canAcquire, isFalse);
        expect(await l.timeUntilNextToken, const Duration(seconds: 1));
      });
    }

    testVirtual('storeTimeout: null waits', () async {
      final l = limiter(
        () => Future.delayed(
          const Duration(minutes: 1),
          () => const RateLimitResult(acquired: false, remainingTokens: 0),
        ),
        timeout: null,
      );
      expect(await l.tryAcquire(), isFalse);
    });

    test('failures reach the global logger', () async {
      addTearDown(DebounceThrottleConfig.reset);
      final messages = <String>[];
      DebounceThrottleConfig.init(
        logLevel: LogLevel.error,
        logHandler: (_, message, __, ___) => messages.add(message),
      );
      await limiter(down).tryAcquire();
      expect(messages.single, contains('storage failed'));
    });

    test('reset lets the error out', () async {
      await expectLater(limiter(down).reset(), throwsStateError);
    });
  });

  group('DistributedRateLimiter', () {
    late AsyncInMemoryRateLimiterStore store;

    setUp(() {
      store = AsyncInMemoryRateLimiterStore();
    });

    test('creates limiter with valid parameters', () {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(seconds: 1),
      );

      expect(limiter.key, 'user-123');
      expect(limiter.maxTokens, 10);
      expect(limiter.refillRate, 1);
    });

    test('throws on empty key', () {
      expect(
        () => DistributedRateLimiter(
          key: '',
          store: store,
          maxTokens: 10,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('throws on invalid maxTokens', () {
      expect(
        () => DistributedRateLimiter(
          key: 'user-123',
          store: store,
          maxTokens: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('throws on invalid refillRate', () {
      expect(
        () => DistributedRateLimiter(
          key: 'user-123',
          store: store,
          maxTokens: 10,
          refillRate: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('tryAcquire succeeds on first call', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(seconds: 1),
      );

      final result = await limiter.tryAcquire();
      expect(result, true);
    });

    test('tryAcquire respects maxTokens', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 3,
        refillRate: 1,
        refillInterval: const Duration(hours: 1), // No refill during test
      );

      // Should succeed 3 times
      expect(await limiter.tryAcquire(), true);
      expect(await limiter.tryAcquire(), true);
      expect(await limiter.tryAcquire(), true);

      // Should fail on 4th
      expect(await limiter.tryAcquire(), false);
    });

    test('tryAcquire with multiple tokens', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      // Acquire 5 tokens
      expect(await limiter.tryAcquire(5), true);

      // Acquire 3 more (total 8, should work)
      expect(await limiter.tryAcquire(3), true);

      // Try to acquire 3 more (would be 11 total, should fail)
      expect(await limiter.tryAcquire(3), false);

      // But 2 should work (total 10)
      expect(await limiter.tryAcquire(2), true);
    });

    test('callAsync returns result when token available', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(seconds: 1),
      );

      final result = await limiter.callAsync(() async => 'success');
      expect(result, 'success');
    });

    test('callAsync returns null when rate limited', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 1,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      // First call succeeds
      final result1 = await limiter.callAsync(() async => 'success');
      expect(result1, 'success');

      // Second call is rate limited
      final result2 = await limiter.callAsync(() async => 'should-fail');
      expect(result2, null);
    });

    test('availableTokens reflects current state', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      expect(await limiter.availableTokens, 10);

      await limiter.tryAcquire(3);
      expect(await limiter.availableTokens, 7);

      await limiter.tryAcquire(5);
      expect(await limiter.availableTokens, 2);
    });

    test('canAcquire checks token availability', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 1,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      expect(await limiter.canAcquire, true);

      await limiter.tryAcquire();
      expect(await limiter.canAcquire, false);
    });

    test('timeUntilNextToken returns zero when tokens available', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(seconds: 1),
      );

      final timeUntil = await limiter.timeUntilNextToken;
      expect(timeUntil, Duration.zero);
    });

    test('timeUntilNextToken calculates correctly when no tokens', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 1,
        refillRate: 2, // 2 tokens per second
        refillInterval: const Duration(seconds: 1),
      );

      await limiter.tryAcquire(); // Use the 1 token

      final timeUntil = await limiter.timeUntilNextToken;
      // Should take 0.5 seconds to get 1 token (2 tokens per second = 0.5s per token)
      expect(timeUntil.inMilliseconds, greaterThan(400));
      expect(timeUntil.inMilliseconds, lessThan(600));
    });

    test('reset restores to full capacity', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      // Use some tokens
      await limiter.tryAcquire(7);
      expect(await limiter.availableTokens, 3);

      // Reset
      await limiter.reset();
      expect(await limiter.availableTokens, 10);
    });

    test('reset clears state from store', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(seconds: 1),
      );

      await limiter.tryAcquire();
      expect(store.containsKey('user-123'), true);

      await limiter.reset();
      expect(store.containsKey('user-123'), false);
    });

    test('enabled=false allows all calls', () async {
      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 1,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
        enabled: false,
      );

      // Should succeed unlimited times
      for (int i = 0; i < 100; i++) {
        expect(await limiter.tryAcquire(), true);
      }
    });

    test('onMetrics callback is called', () async {
      int callCount = 0;
      int? lastTokensRemaining;
      bool? lastAcquired;

      final limiter = DistributedRateLimiter(
        key: 'user-123',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
        onMetrics: (tokensRemaining, acquired) {
          callCount++;
          lastTokensRemaining = tokensRemaining;
          lastAcquired = acquired;
        },
      );

      await limiter.tryAcquire();
      expect(callCount, 1);
      expect(lastTokensRemaining, 9);
      expect(lastAcquired, true);

      // Use all remaining tokens
      for (int i = 0; i < 9; i++) {
        await limiter.tryAcquire();
      }

      // This should fail
      await limiter.tryAcquire();
      expect(lastTokensRemaining, 0);
      expect(lastAcquired, false);
    });

    test('multiple limiters with different keys are independent', () async {
      final limiter1 = DistributedRateLimiter(
        key: 'user-1',
        store: store,
        maxTokens: 5,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      final limiter2 = DistributedRateLimiter(
        key: 'user-2',
        store: store,
        maxTokens: 3,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      // Use all tokens for user-1
      for (int i = 0; i < 5; i++) {
        expect(await limiter1.tryAcquire(), true);
      }
      expect(await limiter1.tryAcquire(), false);

      // User-2 should still have tokens
      expect(await limiter2.tryAcquire(), true);
      expect(await limiter2.tryAcquire(), true);
      expect(await limiter2.tryAcquire(), true);
      expect(await limiter2.tryAcquire(), false);
    });

    test('state persists across limiter instances', () async {
      // Create first limiter and use some tokens
      final limiter1 = DistributedRateLimiter(
        key: 'user-shared',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      await limiter1.tryAcquire(7);
      expect(await limiter1.availableTokens, 3);

      // Create second limiter with same key
      final limiter2 = DistributedRateLimiter(
        key: 'user-shared',
        store: store,
        maxTokens: 10,
        refillRate: 1,
        refillInterval: const Duration(hours: 1),
      );

      // Should see the same state (3 tokens remaining)
      expect(await limiter2.availableTokens, 3);

      // Use 2 more tokens
      await limiter2.tryAcquire(2);

      // First limiter should also see only 1 token
      expect(limiter1.availableTokens, completion(1));
    });

    test('parallel calls never take more than maxTokens', () async {
      final limiter = DistributedRateLimiter(
        key: 'race-key',
        store: store,
        maxTokens: 10,
        refillInterval: const Duration(hours: 1),
      );
      final results =
          await Future.wait(List.generate(20, (_) => limiter.tryAcquire()));
      expect(results.where((r) => r), hasLength(10));
    });
  });
}

class _StubStore implements AsyncRateLimiterStore {
  _StubStore(this.answer);

  final Future<RateLimitResult> Function() answer;

  @override
  Future<RateLimitResult> tryAcquire(RateLimitRequest request) => answer();

  @override
  Future<void> clearState(String key) => answer();
}
