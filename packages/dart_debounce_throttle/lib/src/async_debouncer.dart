// Pure Dart - no Flutter dependencies.
//
// Async debounce controller with auto-cancel.

import 'dart:async';

import 'cancellation_token.dart';
import 'config.dart';
import 'logger.dart';

/// Result wrapper for async debounce operations.
///
/// Distinguishes between:
/// - Cancelled operation: `isCancelled = true`, `value = null`
/// - Successful null result: `isCancelled = false`, `value = null`
///
/// Use [when] for exhaustive handling (both branches required at compile time):
/// ```dart
/// final result = await debouncer.call(() async {
///   return await api.search(query);
/// });
///
/// result.when(
///   onSuccess: (results) => emit(SearchLoaded(results)),
///   onCancelled: () {},  // explicitly acknowledge the cancelled branch
/// );
/// ```
///
/// Use [whenSuccess] / [whenCancelled] for fluent side-effects:
/// ```dart
/// (await debouncer.call(() => searchApi(query)))
///   .whenSuccess((data) => setState(() => _results = data))
///   .whenCancelled(() => setState(() => _loading = false));
/// ```
class DebounceResult<T> {
  /// Whether this operation was cancelled by a newer call.
  final bool isCancelled;

  /// The result value. May be null even if not cancelled
  /// (if the async operation returned null).
  final T? value;

  const DebounceResult._({required this.isCancelled, this.value});

  /// Creates a cancelled result.
  const DebounceResult.cancelled() : this._(isCancelled: true, value: null);

  /// Creates a successful result with the given value.
  const DebounceResult.success(T value)
      : this._(isCancelled: false, value: value);

  /// Whether the operation completed successfully (not cancelled).
  bool get isSuccess => !isCancelled;

  /// Exhaustive pattern match — both branches are required by the compiler.
  ///
  /// Preferred over `if (result.isCancelled)` because the compiler rejects
  /// code that silently ignores the cancelled branch.
  ///
  /// ```dart
  /// // In a ViewModel / BLoC handler:
  /// result.when(
  ///   onSuccess:   (data) => emit(SearchLoaded(data)),
  ///   onCancelled: ()     => emit(SearchIdle()),
  /// );
  /// ```
  R when<R>({
    required R Function(T value) onSuccess,
    required R Function() onCancelled,
  }) =>
      isCancelled ? onCancelled() : onSuccess(value as T);

  /// Run [action] with the result value only if the operation succeeded.
  /// Returns `this` for chaining.
  ///
  /// ```dart
  /// (await debouncer(() => fetchUser(id)))
  ///   .whenSuccess((user) => _user = user)
  ///   .whenCancelled(() => _loading = false);
  /// ```
  DebounceResult<T> whenSuccess(void Function(T value) action) {
    if (isSuccess) action(value as T);
    return this;
  }

  /// Run [action] only if the operation was cancelled by a newer call.
  /// Returns `this` for chaining.
  DebounceResult<T> whenCancelled(void Function() action) {
    if (isCancelled) action();
    return this;
  }

  @override
  String toString() => isCancelled
      ? 'DebounceResult.cancelled'
      : 'DebounceResult.success($value)';
}

/// Debounce with auto-cancel for async operations (search API, autocomplete).
///
/// **Behavior:** Waits for duration before execution, cancels previous pending calls.
///
/// **Difference from Debouncer:** Handles async operations and cancels old results.
/// **Difference from AsyncThrottler:** Debounces (delays), while AsyncThrottler locks immediately.
///
/// **Features:**
/// - Debug mode: `AsyncDebouncer(debugMode: true, name: 'search-api')`
/// - Performance metrics: `onMetrics` callback tracks async execution time
/// - Conditional debouncing: `enabled` parameter to bypass debounce
/// - Reset on error: `resetOnError: true` auto-resets on exceptions
///
/// **Use cases:**
/// - Search API: User types "abc" → only last call executes
/// - Autocomplete: Cancels stale API responses
/// - Real-time validation: Debounce + async server check
///
/// **IMPORTANT:**
/// - Check the [DebounceResult]: a cancelled call is not the same as an action
///   that returned `null`.
/// - Call `dispose()` to prevent memory leaks.
///
/// **Example:**
/// ```dart
/// final debouncer = AsyncDebouncer(
///   debugMode: true,
///   name: 'search',
/// );
///
/// void onSearch(String text) async {
///   final result = await debouncer.call(() async {
///     return await searchApi(text);
///   });
///
///   if (result.isCancelled) return; // Safely ignore cancelled calls
///
///   updateResults(result.value);    // result.value contains the actual data
/// }
///
/// // Don't forget to dispose
/// debouncer.dispose();
/// ```
class AsyncDebouncer with EventLimiterLogging {
  /// Default debounce duration (300ms).
  static Duration get defaultDuration =>
      DebounceThrottleConfig.config.defaultDebounceDuration;

  Duration duration;
  @override
  final bool debugMode;
  @override
  final String? name;

  /// Whether debouncing is enabled. Set to false to bypass debounce.
  final bool enabled;

  /// Whether to reset state on error.
  final bool resetOnError;

  /// Callback for performance metrics.
  final void Function(Duration executionTime, bool cancelled)? onMetrics;

  /// Error handler for exceptions thrown in async debounced callbacks.
  ///
  /// When provided, errors from callbacks will be caught and passed to this handler.
  /// The future will still complete with an error if not handled.
  ///
  /// Example:
  /// ```dart
  /// final debouncer = AsyncDebouncer(
  ///   onError: (error, stackTrace) {
  ///     FirebaseCrashlytics.instance.recordError(error, stackTrace);
  ///   },
  /// );
  /// ```
  final void Function(Object error, StackTrace stackTrace)? onError;

  Timer? _timer;
  int _latestCallId = 0;
  int _executing = 0;
  void Function()? _cancelPendingCompleter;

  AsyncDebouncer({
    Duration? duration,
    this.debugMode = false,
    this.name,
    this.enabled = true,
    this.resetOnError = false,
    this.onMetrics,
    this.onError,
  }) : duration = duration ?? defaultDuration;

  /// Waits for [duration] without a newer call, then runs [action].
  ///
  /// The [DebounceResult] tells a cancelled call from one whose action
  /// returned `null`:
  ///
  /// ```dart
  /// final result = await debouncer.call(() => api.findUser(id));
  /// if (result.isCancelled) return; // A newer call replaced this one.
  ///
  /// final user = result.value; // May be null: user not found.
  /// ```
  ///
  /// An error thrown by [action] completes the returned future with that
  /// error, unless a newer call has already replaced this one.
  ///
  /// Can be called directly as a function: `debouncer(() async => ...)`
  Future<DebounceResult<T>> call<T>(Future<T> Function() action) =>
      _debounce((_) => action(), reportSuperseded: true);

  /// Like [call], but passes a [CancellationToken] to [action].
  ///
  /// The token is cancelled when a newer call, [cancel] or [dispose] replaces
  /// this one. Use it to stop a request whose answer is no longer needed:
  ///
  /// ```dart
  /// final result = await debouncer.callWithToken((token) {
  ///   final dioToken = CancelToken();
  ///   token.onCancel(dioToken.cancel);
  ///   return dio.get('/search', cancelToken: dioToken);
  /// });
  /// ```
  ///
  /// Errors thrown after the token was cancelled are expected, so they are not
  /// passed to [onError]. With [enabled] false, no call replaces another and
  /// the token is never cancelled.
  Future<DebounceResult<T>> callWithToken<T>(
    Future<T> Function(CancellationToken token) action,
  ) =>
      _debounce(action, reportSuperseded: false);

  Future<DebounceResult<T>> _debounce<T>(
    Future<T> Function(CancellationToken token) action, {
    required bool reportSuperseded,
  }) async {
    final token = CancellationToken();
    final startTime = DateTime.now();

    // Skip debounce if disabled
    if (!enabled) {
      debugLog('AsyncDebounce bypassed (disabled)');
      try {
        final result = await action(token);
        final executionTime = DateTime.now().difference(startTime);
        onMetrics?.call(executionTime, false);
        return DebounceResult.success(result);
      } catch (e) {
        if (resetOnError) {
          debugLog('Error occurred, state reset');
        }
        rethrow;
      }
    }

    // Cancel old timer and complete old completer
    _timer?.cancel();
    if (_cancelPendingCompleter != null) {
      _cancelPendingCompleter!();
      debugLog('AsyncDebounce cancelled previous call');
      final cancelTime = DateTime.now().difference(startTime);
      onMetrics?.call(cancelTime, true);
    }

    final currentCallId = ++_latestCallId;
    final completer = Completer<DebounceResult<T>>();

    // Settles this call as cancelled. Runs when a newer call or cancel()
    // supersedes it, so past that point the completer is already completed.
    _cancelPendingCompleter = () {
      if (!completer.isCompleted) {
        completer.complete(DebounceResult<T>.cancelled());
      }
      token.cancel();
    };

    _timer = Timer(duration, () async {
      debugLog('AsyncDebounce executing async action');
      _executing++;
      try {
        final result = await action(token);
        if (completer.isCompleted) {
          debugLog('AsyncDebounce cancelled after execution');
          return;
        }
        final executionTime = DateTime.now().difference(startTime);
        debugLog(
          'AsyncDebounce completed in ${executionTime.inMilliseconds}ms',
        );
        onMetrics?.call(executionTime, false);
        completer.complete(DebounceResult.success(result));
      } catch (e, stackTrace) {
        debugLog('AsyncDebounce error: $e');

        // Call error handler if provided
        if (onError != null && (reportSuperseded || !token.isCancelled)) {
          try {
            onError!(e, stackTrace);
          } catch (handlerError) {
            debugLog('Error in onError handler: $handlerError');
          }
        }
        if (!completer.isCompleted) {
          completer.completeError(e, stackTrace);
        }
      } finally {
        _executing--;
        // A superseded call must not touch the state of the newer one.
        if (currentCallId == _latestCallId) _cancelPendingCompleter = null;
      }
    });

    return completer.future;
  }

  /// Alias for [call], which returns the same result since 3.0.0.
  @Deprecated('Use call() instead. Will be removed in 4.0.0')
  Future<DebounceResult<T>> callWithResult<T>(Future<T> Function() action) =>
      call(action);

  /// Cancel pending operations.
  void cancel() {
    _timer?.cancel();
    _timer = null;

    if (_cancelPendingCompleter != null) {
      _cancelPendingCompleter!();
      _cancelPendingCompleter = null;
    }

    _latestCallId++;
  }

  void dispose() {
    cancel();
  }

  /// Whether a call is waiting for the debounce delay to pass.
  bool get isPending => _timer?.isActive ?? false;

  /// Whether an action is currently running (its delay has already passed).
  bool get isExecuting => _executing > 0;
}
