// Pure Dart - no Flutter dependencies.
//
// Storage for DistributedRateLimiter.

import 'dart:math' as math;

/// The state of one token bucket.
class RateLimiterState {
  /// Tokens in the bucket at [lastRefillMicroseconds].
  final double tokens;

  /// When [tokens] was computed, in microseconds since the epoch.
  final int lastRefillMicroseconds;

  const RateLimiterState({
    required this.tokens,
    required this.lastRefillMicroseconds,
  });

  @override
  String toString() =>
      'RateLimiterState(tokens: $tokens, lastRefill: $lastRefillMicroseconds)';
}

/// The answer of an [AsyncRateLimiterStore].
class RateLimitResult {
  /// Whether the requested tokens were taken.
  final bool acquired;

  /// Tokens left in the bucket, with fractions.
  final double remainingTokens;

  const RateLimitResult({
    required this.acquired,
    required this.remainingTokens,
  });

  @override
  String toString() =>
      'RateLimitResult(acquired: $acquired, remainingTokens: $remainingTokens)';
}

/// A request to take [tokens] from the bucket called [key].
class RateLimitRequest {
  /// Identifies the bucket.
  final String key;

  /// How many tokens to take. 0 only asks how many there are.
  final int tokens;

  /// Size of the bucket. A bucket that was never used is full.
  final int maxTokens;

  /// Tokens added per [refillInterval], continuously rather than in steps.
  final int refillRate;

  /// The time it takes to add [refillRate] tokens.
  final Duration refillInterval;

  const RateLimitRequest({
    required this.key,
    required this.tokens,
    required this.maxTokens,
    required this.refillRate,
    required this.refillInterval,
  });

  /// The token bucket calculation, for stores that compute in Dart.
  ///
  /// Pass the stored state, or null if there is none, and store the returned
  /// one. The caller must make sure that nothing else changes the bucket in
  /// between; see [AsyncRateLimiterStore].
  (RateLimiterState, RateLimitResult) apply(
    RateLimiterState? current, {
    required DateTime now,
  }) {
    final nowMicros = now.microsecondsSinceEpoch;
    var available = maxTokens.toDouble();
    if (current != null) {
      // Never negative: clocks can be set back.
      final elapsed = math.max(0, nowMicros - current.lastRefillMicroseconds);
      final refill = elapsed / refillInterval.inMicroseconds * refillRate;
      available = math.min(available, current.tokens + refill);
    }

    final acquired = available >= tokens;
    final remaining = acquired ? available - tokens : available;
    return (
      RateLimiterState(tokens: remaining, lastRefillMicroseconds: nowMicros),
      RateLimitResult(acquired: acquired, remainingTokens: remaining),
    );
  }
}

/// Where a `DistributedRateLimiter` keeps its token buckets.
///
/// For Redis use the package `dart_debounce_throttle_redis`.
///
/// **Your own store:** [tryAcquire] must be atomic across all servers that use
/// the storage. If it reads and writes in two separate steps, two servers can
/// both take the last token. Let the database do it in one step (a script or a
/// single statement), or hold a lock on the row while
/// [RateLimitRequest.apply] computes the new state:
///
/// ```dart
/// class PostgresRateLimiterStore implements AsyncRateLimiterStore {
///   @override
///   Future<RateLimitResult> tryAcquire(RateLimitRequest request) {
///     return database.transaction((tx) async {
///       await tx.lockKey(request.key); // pg_advisory_xact_lock
///       final current = await tx.readBucket(request.key);
///       final (next, result) = request.apply(current, now: await tx.now());
///       await tx.writeBucket(request.key, next);
///       return result;
///     });
///   }
///   // ...
/// }
/// ```
///
/// Take the time from the storage, as above, if the clocks of your servers may
/// differ. Let errors out: the limiter decides what to do with them.
abstract interface class AsyncRateLimiterStore {
  /// Takes the tokens if there are enough, as one atomic step.
  Future<RateLimitResult> tryAcquire(RateLimitRequest request);

  /// Forgets the bucket called [key], which makes it full again.
  Future<void> clearState(String key);
}

/// Keeps the buckets in the memory of this process.
///
/// For tests and for a single server. The buckets are not shared with other
/// processes, and they stay in memory until they are cleared.
class AsyncInMemoryRateLimiterStore implements AsyncRateLimiterStore {
  final Map<String, RateLimiterState> _states = {};

  // Runs without a pause between read and write, so it is atomic.
  @override
  Future<RateLimitResult> tryAcquire(RateLimitRequest request) async {
    final (next, result) =
        request.apply(_states[request.key], now: DateTime.now());
    if (request.tokens > 0) _states[request.key] = next;
    return result;
  }

  @override
  Future<void> clearState(String key) async => _states.remove(key);

  /// Forgets all buckets.
  Future<void> clearAll() async => _states.clear();

  /// Get the number of keys stored.
  int get keyCount => _states.length;

  /// Check if a key exists in the store.
  bool containsKey(String key) => _states.containsKey(key);
}
