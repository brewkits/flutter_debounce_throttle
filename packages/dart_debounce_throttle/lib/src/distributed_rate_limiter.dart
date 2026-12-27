// Pure Dart - no Flutter dependencies.
//
// Token bucket rate limiter with shared state.

import 'dart:async';

import 'logger.dart';
import 'rate_limiter_store.dart';

/// What a [DistributedRateLimiter] answers while its storage does not work.
enum StoreFailurePolicy {
  /// Allow the call ("fail open"): an outage of the storage does not take your
  /// service down, but nothing is limited until it is back.
  allow,

  /// Reject the call ("fail closed"): the limit always holds, but an outage of
  /// the storage blocks every call.
  deny,
}

/// Token bucket rate limiter that shares its state between servers.
///
/// ```dart
/// final limiter = DistributedRateLimiter(
///   key: 'user:$userId',
///   store: store, // One store for all limiters.
///   maxTokens: 100,
///   refillRate: 10,
///   refillInterval: Duration(seconds: 1),
/// );
///
/// if (!await limiter.tryAcquire()) {
///   return Response(429);
/// }
/// ```
///
/// The object is cheap: create one per request with the key of the user, or
/// whatever you want to limit. The limit is as strict as the [store]; see
/// [AsyncRateLimiterStore]. For Redis use the package
/// `dart_debounce_throttle_redis`, and for a single process `RateLimiter`.
class DistributedRateLimiter with EventLimiterLogging {
  /// Identifies the bucket, for example by user ID, IP address or API key.
  final String key;

  /// Where the buckets are kept.
  final AsyncRateLimiterStore store;

  /// Maximum tokens in the bucket (burst capacity).
  final int maxTokens;

  /// Number of tokens to add per [refillInterval].
  final int refillRate;

  /// How often tokens are refilled.
  final Duration refillInterval;

  /// Whether rate limiting is enabled. If false, all calls succeed.
  final bool enabled;

  /// What to answer when the [store] fails or does not answer in time.
  final StoreFailurePolicy onStoreFailure;

  /// How long to wait for the [store] before treating it as failed.
  ///
  /// Null waits forever. Some clients never answer once their connection is
  /// lost, so keep a limit if your calls must not hang with them.
  final Duration? storeTimeout;

  /// Called with every error of the [store], including timeouts. Failures are
  /// also sent to the global logger at error level.
  final void Function(Object error, StackTrace stackTrace)? onError;

  @override
  final bool debugMode;

  @override
  final String? name;

  /// Called after each [tryAcquire].
  final void Function(int tokensRemaining, bool acquired)? onMetrics;

  /// Creates a limiter for the bucket called [key].
  DistributedRateLimiter({
    required this.key,
    required this.store,
    required this.maxTokens,
    this.refillRate = 1,
    this.refillInterval = const Duration(seconds: 1),
    this.enabled = true,
    this.onStoreFailure = StoreFailurePolicy.allow,
    this.storeTimeout = const Duration(seconds: 1),
    this.onError,
    this.debugMode = false,
    this.name,
    this.onMetrics,
  })  : assert(key.isNotEmpty, 'key cannot be empty'),
        assert(maxTokens > 0, 'maxTokens must be positive'),
        assert(refillRate > 0, 'refillRate must be positive'),
        assert(
            refillInterval > Duration.zero, 'refillInterval must be positive');

  /// Takes [tokens] tokens. Returns false if there are not enough.
  ///
  /// If the [store] fails, [onStoreFailure] decides.
  ///
  /// Throws a [RangeError] if [tokens] is negative.
  Future<bool> tryAcquire([int tokens = 1]) async {
    RangeError.checkNotNegative(tokens, 'tokens');
    if (!enabled) {
      debugLog('Rate limiting disabled for key "$key", allowing acquire');
      onMetrics?.call(maxTokens, true);
      return true;
    }

    final result = await _ask(tokens);
    debugLog('${result.acquired ? 'Acquired' : 'Failed to acquire'} $tokens '
        'token(s) for key "$key", '
        '${result.remainingTokens.toStringAsFixed(2)} remaining');
    onMetrics?.call(result.remainingTokens.floor(), result.acquired);
    return result.acquired;
  }

  Future<RateLimitResult> _ask(int tokens) async {
    try {
      final answer = store.tryAcquire(RateLimitRequest(
        key: key,
        tokens: tokens,
        maxTokens: maxTokens,
        refillRate: refillRate,
        refillInterval: refillInterval,
      ));
      final limit = storeTimeout;
      return await (limit == null ? answer : answer.timeout(limit));
    } catch (e, stackTrace) {
      if (EventLimiterLogger.isEnabled) {
        EventLimiterLogger.error(
          'Rate limiter storage failed for key "$key": $e',
          name: name ?? 'DistributedRateLimiter',
        );
      }
      onError?.call(e, stackTrace);
      final allow = onStoreFailure == StoreFailurePolicy.allow;
      return RateLimitResult(
        acquired: allow,
        remainingTokens: allow ? maxTokens.toDouble() : 0,
      );
    }
  }

  /// Execute async [callback] if a token is available, otherwise return null.
  Future<T?> callAsync<T>(Future<T> Function() callback,
      [int tokens = 1]) async {
    if (await tryAcquire(tokens)) {
      return await callback();
    }
    return null;
  }

  /// Get current available tokens (rounded down). Takes none.
  Future<int> get availableTokens async =>
      (await _ask(0)).remainingTokens.floor();

  /// Whether at least one token is available. Takes none.
  ///
  /// Another call may take it before you do; use [tryAcquire] to decide.
  Future<bool> get canAcquire async => (await _ask(0)).remainingTokens >= 1;

  /// Time until the next token is available, for example for a `Retry-After`
  /// header. [Duration.zero] if there is one now.
  Future<Duration> get timeUntilNextToken async {
    final missing = 1 - (await _ask(0)).remainingTokens;
    if (missing <= 0) return Duration.zero;
    return Duration(
      microseconds:
          (missing / refillRate * refillInterval.inMicroseconds).ceil(),
    );
  }

  /// Fills the bucket again, for all servers.
  ///
  /// Unlike [tryAcquire], this lets an error of the [store] out.
  Future<void> reset() async {
    await store.clearState(key);
    debugLog('Reset key "$key" to full capacity ($maxTokens tokens)');
  }

  /// Alias for [reset]. A limiter holds nothing that needs disposing, and this
  /// fills the bucket again for all servers.
  @Deprecated('Use reset() if you want a full bucket, otherwise nothing. '
      'Will be removed in 4.0.0')
  Future<void> dispose() => reset();
}
