// Pure Dart - no Flutter dependencies.
//
// Async throttle controller with lock-based execution.

import 'dart:async';

import 'config.dart';
import 'logger.dart';
import 'throttler_result.dart';
import 'throttler.dart';

/// Prevents duplicate async operations by locking until Future completes.
///
/// **Behavior:** Locks during async execution, auto-unlocks after timeout.
///
/// **Difference from Throttler:** Process-based (waits for completion) vs time-based (fixed duration).
/// **Difference from AsyncDebouncer:** Locks immediately, while AsyncDebouncer delays execution.
///
/// **Features:**
/// - Debug mode: `AsyncThrottler(debugMode: true, name: 'form-submit')`
/// - Performance metrics: `onMetrics` callback tracks async execution time
/// - Conditional throttling: `enabled` parameter to bypass throttle
/// - Reset on error: `resetOnError: true` auto-resets on exceptions
/// - Custom timeout: `maxDuration` parameter (default 15s)
///
/// **Use cases:**
/// - Form submission: Prevent double-submit
/// - File upload: Lock during upload
/// - Payment: Prevent duplicate charges
///
/// **Example:**
/// ```dart
/// final throttler = AsyncThrottler(
///   debugMode: true,
///   name: 'submit',
///   maxDuration: Duration(seconds: 30),
///   onMetrics: (duration, executed) {
///     print('Submit took: $duration, executed: $executed');
///   },
/// );
///
/// void onSubmit() async {
///   await throttler.call(() async {
///     await api.submit();
///   });
/// }
///
/// // Don't forget to dispose
/// throttler.dispose();
/// ```
class AsyncThrottler with EventLimiterLogging {
  /// Default timeout duration.
  static Duration get defaultTimeout =>
      DebounceThrottleConfig.config.defaultAsyncTimeout;

  /// Maximum duration before auto-unlock (default 15s for APIs, 60s+ for uploads).
  Duration? maxDuration;

  @override
  final bool debugMode;

  @override
  final String? name;

  /// Whether throttling is enabled. Set to false to bypass throttle.
  final bool enabled;

  /// Whether to reset state on error.
  final bool resetOnError;

  /// Callback for performance metrics.
  final void Function(Duration executionTime, bool executed)? onMetrics;

  /// Error handler for exceptions thrown in async throttled callbacks.
  ///
  /// When provided, errors from callbacks will be caught and passed to this handler.
  /// The future will still complete with an error if not handled.
  ///
  /// Example:
  /// ```dart
  /// final throttler = AsyncThrottler(
  ///   onError: (error, stackTrace) {
  ///     FirebaseCrashlytics.instance.recordError(error, stackTrace);
  ///   },
  /// );
  /// ```
  final void Function(Object error, StackTrace stackTrace)? onError;

  bool _isLocked = false;
  Timer? _timeoutTimer;

  // Identifies the call that owns the lock. A call that outlived its timeout
  // or a reset() must not release a lock taken by a later call.
  int _lockId = 0;

  AsyncThrottler({
    Duration? maxDuration,
    this.debugMode = false,
    this.name,
    this.enabled = true,
    this.resetOnError = false,
    this.onMetrics,
    this.onError,
  }) : maxDuration = maxDuration ?? defaultTimeout;

  /// Execute async operation with lock protection.
  ///
  /// Returns [ThrottlerResult.executed] once [callback] has completed, or
  /// [ThrottlerResult.dropped] at once if the throttler is locked. An error
  /// thrown by [callback] completes the returned future with that error.
  Future<ThrottlerResult> call(Future<void> Function() callback) async {
    final startTime = DateTime.now();

    // Skip throttle if disabled
    if (!enabled) {
      debugLog('AsyncThrottle bypassed (disabled)');
      try {
        await callback();
        final executionTime = DateTime.now().difference(startTime);
        onMetrics?.call(executionTime, true);
      } catch (e, stackTrace) {
        // Call error handler if provided
        if (onError != null) {
          try {
            onError!(e, stackTrace);
          } catch (handlerError) {
            debugLog('Error in onError handler: $handlerError');
          }
        }

        if (resetOnError) {
          debugLog('Error occurred, resetting lock state');
        }
        rethrow;
      }
      return const ThrottlerResult.executed();
    }

    if (_isLocked) {
      debugLog('AsyncThrottle blocked (locked)');
      onMetrics?.call(Duration.zero, false);
      return const ThrottlerResult.dropped();
    }

    _isLocked = true;
    final lockId = ++_lockId;
    debugLog('AsyncThrottle locked');

    if (maxDuration != null) {
      _timeoutTimer = Timer(maxDuration!, () {
        debugLog('AsyncThrottle timeout reached, auto-unlocking');
        _unlock();
      });
    }

    try {
      await callback();
      final executionTime = DateTime.now().difference(startTime);
      debugLog('AsyncThrottle completed in ${executionTime.inMilliseconds}ms');
      onMetrics?.call(executionTime, true);
      return const ThrottlerResult.executed();
    } catch (e, stackTrace) {
      debugLog('AsyncThrottle error: $e');

      // Call error handler if provided
      if (onError != null) {
        try {
          onError!(e, stackTrace);
        } catch (handlerError) {
          debugLog('Error in onError handler: $handlerError');
        }
      }

      // `finally` releases the lock, but only if this call still owns it.
      rethrow;
    } finally {
      if (_isLocked && lockId == _lockId) {
        _unlock();
        debugLog('AsyncThrottle unlocked');
      }
    }
  }

  void _unlock() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    _isLocked = false;
  }

  /// Wraps callback for builders.
  VoidCallback? wrap(Future<void> Function()? callback) {
    if (callback == null) return null;
    return () => call(callback);
  }

  /// Whether the throttler is currently locked (busy).
  bool get isLocked => _isLocked;

  /// Reset throttler state, allowing immediate execution.
  void reset() {
    _unlock();
    debugLog('AsyncThrottle reset');
  }

  void dispose() => _unlock();
}
