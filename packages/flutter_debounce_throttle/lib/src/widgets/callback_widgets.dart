// Flutter widget wrappers for throttle and debounce operations.

import 'dart:async';

// Needed for InkWell. Newer Flutter versions deprecate this library in favour of
// package:material_ui. Do not switch yet: an InkWell from there fails with "No
// Material widget found" in every app that still uses flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';

/// Throttled callback wrapper. Prefer ThrottledInkWell for tap events.
@Deprecated('Use ThrottledBuilder instead. Will be removed in 4.0.0')
class ThrottledCallback extends StatefulWidget {
  final VoidCallback? onPressed;
  final Duration? duration;
  final Widget Function(BuildContext context, VoidCallback? throttledCallback)
      builder;

  const ThrottledCallback({
    super.key,
    required this.onPressed,
    required this.builder,
    this.duration,
  });

  @override
  State<ThrottledCallback> createState() => _ThrottledCallbackState();
}

class _ThrottledCallbackState extends State<ThrottledCallback> {
  late final Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = Throttler(duration: widget.duration);
  }

  @override
  void didUpdateWidget(ThrottledCallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _throttler.duration = widget.duration ?? Throttler.defaultDuration;
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _throttler.wrap(widget.onPressed));
  }
}

/// Universal throttle builder that works with ANY widget.
///
/// **Usage:**
/// ```dart
/// ThrottledBuilder(
///   duration: Duration(milliseconds: 500),
///   builder: (context, throttle) {
///     return InkWell(
///       onTap: throttle(() => handleTap()),
///       onLongPress: throttle(() => handleLongPress()),
///       child: MyWidget(),
///     );
///   },
/// )
/// ```
class ThrottledBuilder extends StatefulWidget {
  final Duration? duration;
  final Widget Function(
    BuildContext context,
    VoidCallback? Function(VoidCallback? action) throttle,
  ) builder;

  const ThrottledBuilder({
    super.key,
    required this.builder,
    this.duration,
  });

  @override
  State<ThrottledBuilder> createState() => _ThrottledBuilderState();
}

class _ThrottledBuilderState extends State<ThrottledBuilder> {
  late Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = Throttler(duration: widget.duration);
  }

  @override
  void didUpdateWidget(ThrottledBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _throttler.dispose();
      _throttler = Throttler(duration: widget.duration);
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _throttler.wrap);
  }
}

/// Universal debounce builder that works with ANY widget.
///
/// **Usage:**
/// ```dart
/// DebouncedBuilder(
///   duration: Duration(milliseconds: 300),
///   builder: (context, debounce) {
///     return Slider(
///       onChanged: (value) => debounce(() => saveValue(value)),
///     );
///   },
/// )
/// ```
class DebouncedBuilder extends StatefulWidget {
  final Duration? duration;
  final Widget Function(
    BuildContext context,
    VoidCallback? Function(VoidCallback? action) debounce,
  ) builder;

  const DebouncedBuilder({
    super.key,
    required this.builder,
    this.duration,
  });

  @override
  State<DebouncedBuilder> createState() => _DebouncedBuilderState();
}

class _DebouncedBuilderState extends State<DebouncedBuilder> {
  late Debouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _debouncer = Debouncer(duration: widget.duration);
  }

  @override
  void didUpdateWidget(DebouncedBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.dispose();
      _debouncer = Debouncer(duration: widget.duration);
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _debouncer.wrap);
  }
}

/// Universal async throttle builder that works with ANY widget.
///
/// **Always check `mounted` before using BuildContext after await!**
///
/// **Usage:**
/// ```dart
/// AsyncThrottledBuilder(
///   maxDuration: Duration(seconds: 15),
///   builder: (context, throttle) {
///     return ElevatedButton(
///       onPressed: throttle(() async {
///         await api.submit();
///         if (!mounted) return;
///         Navigator.pop(context);
///       }),
///       child: Text('Submit'),
///     );
///   },
/// )
/// ```
class AsyncThrottledBuilder extends StatefulWidget {
  final Duration? maxDuration;
  final Widget Function(
    BuildContext context,
    VoidCallback? Function(Future<void> Function()? action) throttle,
  ) builder;

  const AsyncThrottledBuilder({
    super.key,
    required this.builder,
    this.maxDuration,
  });

  @override
  State<AsyncThrottledBuilder> createState() => _AsyncThrottledBuilderState();
}

class _AsyncThrottledBuilderState extends State<AsyncThrottledBuilder> {
  late AsyncThrottler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = AsyncThrottler(maxDuration: widget.maxDuration);
  }

  @override
  void didUpdateWidget(AsyncThrottledBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.maxDuration != widget.maxDuration) {
      _throttler.dispose();
      _throttler = AsyncThrottler(maxDuration: widget.maxDuration);
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _throttler.wrap);
  }
}

/// Universal async debounce builder that works with ANY widget.
///
/// **Always check `mounted` before setState after await!**
///
/// **Usage:**
/// ```dart
/// AsyncDebouncedBuilder(
///   duration: Duration(milliseconds: 300),
///   builder: (context, debounce) {
///     return TextField(
///       onChanged: (text) => debounce(() async {
///         final results = await searchApi(text);
///         if (!mounted) return;
///         setState(() => _results = results);
///       }),
///     );
///   },
/// )
/// ```
class AsyncDebouncedBuilder extends StatefulWidget {
  final Duration? duration;
  final Widget Function(
    BuildContext context,
    void Function(Future<void> Function() action) debounce,
  ) builder;

  const AsyncDebouncedBuilder({
    super.key,
    required this.builder,
    this.duration,
  });

  @override
  State<AsyncDebouncedBuilder> createState() => _AsyncDebouncedBuilderState();
}

class _AsyncDebouncedBuilderState extends State<AsyncDebouncedBuilder> {
  late AsyncDebouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _debouncer = AsyncDebouncer(duration: widget.duration);
  }

  @override
  void didUpdateWidget(AsyncDebouncedBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.dispose();
      _debouncer = AsyncDebouncer(duration: widget.duration);
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  void _wrapDebounce(Future<void> Function() action) {
    _debouncer.call(action);
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _wrapDebounce);
  }
}

/// Async debounced callback wrapper with auto-cancel for search/autocomplete.
@Deprecated(
    'Use DebouncedQueryBuilder instead, or DebouncedBuilder without async work. Will be removed in 4.0.0')
class AsyncDebouncedCallback extends StatefulWidget {
  final void Function(String)? onChanged;
  final Duration? duration;
  final Widget Function(
      BuildContext context, void Function(String)? debouncedCallback) builder;

  const AsyncDebouncedCallback({
    super.key,
    required this.onChanged,
    required this.builder,
    this.duration,
  });

  @override
  State<AsyncDebouncedCallback> createState() => _AsyncDebouncedCallbackState();
}

class _AsyncDebouncedCallbackState extends State<AsyncDebouncedCallback> {
  late final AsyncDebouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _debouncer = AsyncDebouncer(duration: widget.duration);
  }

  @override
  void didUpdateWidget(AsyncDebouncedCallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.duration = widget.duration ?? AsyncDebouncer.defaultDuration;
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onChanged == null) {
      return widget.builder(context, null);
    }

    return widget.builder(context, (text) {
      _debouncer.call(() async {
        widget.onChanged!(text);
      });
    });
  }
}

/// Enhanced async debounced query builder with loading state and error handling.
///
/// Perfect for search/autocomplete with async API calls.
///
/// **Features:**
/// - Auto loading state management
/// - Built-in error handling
/// - Safe setState (auto-checks mounted)
/// - Ignores outdated answers; [DebouncedQueryBuilder.withToken] also lets you
///   stop their requests
/// - Generic type support
///
/// **Example:**
/// ```dart
/// DebouncedQueryBuilder<List<User>>(
///   onQuery: (text) async => await searchApi(text),
///   onResult: (results) => setState(() => _searchResults = results),
///   onError: (error, stack) => showSnackbar('Error: $error'),
///   builder: (context, search, isLoading) => TextField(
///     onChanged: search,
///     decoration: InputDecoration(
///       suffixIcon: isLoading ? CircularProgressIndicator() : Icon(Icons.search),
///     ),
///   ),
/// )
/// ```
class DebouncedQueryBuilder<T> extends StatefulWidget {
  /// Async query function. Called after debounce delay.
  final Future<T> Function(String value)? onQuery;

  final Future<T> Function(String value, CancellationToken token)?
      _onQueryWithToken;

  /// Called with the result when query succeeds.
  final void Function(T result)? onResult;

  /// Called when query throws an error.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// Called at once, without the debounce delay, when the text is empty.
  ///
  /// The query that is waiting or running is cancelled, and `onQuery` is not
  /// called. Use it to remove the old results. Without [onClear], an empty text
  /// is a query like any other.
  ///
  /// `TextEditingController.clear()` does not trigger `TextField.onChanged`, so
  /// a clear button also has to call `search('')`.
  final VoidCallback? onClear;

  /// Debounce duration. Defaults to 300ms.
  final Duration? duration;

  /// Builder function.
  /// - `search`: Debounced search callback (call with text input)
  /// - `isLoading`: True while query is in progress
  final Widget Function(
    BuildContext context,
    void Function(String)? search,
    bool isLoading,
  ) builder;

  const DebouncedQueryBuilder({
    super.key,
    required this.onQuery,
    required this.builder,
    this.onResult,
    this.onError,
    this.onClear,
    this.duration,
  }) : _onQueryWithToken = null;

  /// Passes a [CancellationToken] to [onQuery], to stop outdated requests
  /// instead of only ignoring their answers.
  ///
  /// The token is cancelled when a newer search starts to wait, when the text
  /// is cleared with [onClear], and when the widget is removed.
  ///
  /// ```dart
  /// DebouncedQueryBuilder<List<User>>.withToken(
  ///   onQuery: (text, token) {
  ///     final dioToken = CancelToken();
  ///     token.onCancel(dioToken.cancel);
  ///     return api.search(text, cancelToken: dioToken);
  ///   },
  ///   ...
  /// )
  /// ```
  const DebouncedQueryBuilder.withToken({
    super.key,
    required Future<T> Function(String value, CancellationToken token)? onQuery,
    required this.builder,
    this.onResult,
    this.onError,
    this.onClear,
    this.duration,
  })  : onQuery = null,
        _onQueryWithToken = onQuery;

  @override
  State<DebouncedQueryBuilder<T>> createState() =>
      _DebouncedQueryBuilderState<T>();
}

class _DebouncedQueryBuilderState<T> extends State<DebouncedQueryBuilder<T>> {
  late final AsyncDebouncer _debouncer;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _debouncer = AsyncDebouncer(duration: widget.duration);
  }

  @override
  void didUpdateWidget(DebouncedQueryBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.duration = widget.duration ?? AsyncDebouncer.defaultDuration;
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  bool get _hasQuery =>
      widget.onQuery != null || widget._onQueryWithToken != null;

  Future<T> _query(String text, CancellationToken token) {
    final onQueryWithToken = widget._onQueryWithToken;
    return onQueryWithToken != null
        ? onQueryWithToken(text, token)
        : widget.onQuery!(text);
  }

  Future<void> _handleQuery(String text) async {
    if (!_hasQuery) return;

    final onClear = widget.onClear;
    if (text.isEmpty && onClear != null) {
      _debouncer.cancel();
      if (!mounted) return;
      setState(() => _isLoading = false);
      onClear();
      return;
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final result = await _debouncer.callWithToken(
        (token) => _query(text, token),
      );

      // Cancelled calls keep the loading state: a newer call owns it now.
      if (result.isSuccess && mounted) {
        setState(() => _isLoading = false);
        widget.onResult?.call(result.value as T);
      }
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      // Without a handler it is an uncaught error, not a silent one.
      if (widget.onError == null) rethrow;
      widget.onError!(error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      _hasQuery ? _handleQuery : null,
      _isLoading,
    );
  }
}

/// Async callback wrapper. Locks until Future completes (for form submit).
@Deprecated('Use AsyncThrottledBuilder instead. Will be removed in 4.0.0')
class AsyncThrottledCallback extends StatefulWidget {
  final Future<void> Function()? onPressed;
  final Duration? maxDuration;
  final Widget Function(
      BuildContext context, VoidCallback? asyncThrottledCallback) builder;

  const AsyncThrottledCallback({
    super.key,
    required this.onPressed,
    required this.builder,
    this.maxDuration,
  });

  @override
  State<AsyncThrottledCallback> createState() => _AsyncThrottledCallbackState();
}

class _AsyncThrottledCallbackState extends State<AsyncThrottledCallback> {
  late final AsyncThrottler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = AsyncThrottler(maxDuration: widget.maxDuration);
  }

  @override
  void didUpdateWidget(AsyncThrottledCallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.maxDuration != widget.maxDuration) {
      _throttler.maxDuration =
          widget.maxDuration ?? AsyncThrottler.defaultTimeout;
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _throttler.wrap(widget.onPressed));
  }
}

/// Enhanced async callback wrapper with loading state and error handling.
///
/// **Features:**
/// - Auto loading state management
/// - Built-in error handling
/// - Safe setState (auto-checks mounted)
/// - Prevents duplicate submissions
///
/// `onSuccess` and `onError` also run if the widget was removed in the
/// meantime, so check `context.mounted` before using the context in them.
///
/// **Example:**
/// ```dart
/// AsyncThrottledCallbackBuilder(
///   onPressed: () async {
///     await api.submitForm();
///     if (context.mounted) Navigator.pop(context);
///   },
///   onError: (error, stack) => showSnackbar('Error: $error'),
///   builder: (context, callback, isLoading) => ElevatedButton(
///     onPressed: isLoading ? null : callback,
///     child: isLoading ? CircularProgressIndicator() : Text('Submit'),
///   ),
/// )
/// ```
class AsyncThrottledCallbackBuilder extends StatefulWidget {
  final Future<void> Function()? onPressed;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final VoidCallback? onSuccess;

  /// If set, the button unlocks after this time even if [onPressed] is still
  /// running, so the action can then be started a second time. Leave it null
  /// for actions that must never overlap, such as payments.
  final Duration? maxDuration;
  final Widget Function(
    BuildContext context,
    VoidCallback? callback,
    bool isLoading,
  ) builder;

  const AsyncThrottledCallbackBuilder({
    super.key,
    required this.onPressed,
    required this.builder,
    this.onError,
    this.onSuccess,
    this.maxDuration,
  });

  @override
  State<AsyncThrottledCallbackBuilder> createState() =>
      _AsyncThrottledCallbackBuilderState();
}

class _AsyncThrottledCallbackBuilderState
    extends State<AsyncThrottledCallbackBuilder> {
  late final AsyncThrottler _throttler;
  bool _isLoading = false;
  int _runId = 0;
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    _throttler = AsyncThrottler(maxDuration: widget.maxDuration);
  }

  @override
  void didUpdateWidget(AsyncThrottledCallbackBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.maxDuration != widget.maxDuration) {
      _throttler.maxDuration =
          widget.maxDuration ?? AsyncThrottler.defaultTimeout;
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _throttler.dispose();
    super.dispose();
  }

  Future<void> _handlePress() async {
    if (_isLoading || widget.onPressed == null) return;

    final runId = ++_runId;
    setState(() => _isLoading = true);

    try {
      final running = _throttler.call(() async {
        await widget.onPressed!();
      });
      // Only an explicit limit unlocks the button early. By default it stays
      // locked until the action finishes, which is what payments need.
      final limit = widget.maxDuration;
      if (limit != null) {
        _timeoutTimer = Timer(limit, () => _finishRun(runId));
      }
      await running;

      _finishRun(runId);
      widget.onSuccess?.call();
    } catch (error, stackTrace) {
      _finishRun(runId);
      // Without a handler it is an uncaught error, not a silent one.
      if (widget.onError == null) rethrow;
      widget.onError!(error, stackTrace);
    }
  }

  void _finishRun(int runId) {
    // A run that outlived maxDuration must not end the loading state of the
    // run started after it.
    if (!mounted || runId != _runId) return;
    _timeoutTimer?.cancel();
    if (_isLoading) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      widget.onPressed == null ? null : _handlePress,
      _isLoading,
    );
  }
}

/// Advanced async throttled callback builder with concurrency control.
///
/// **Concurrency modes:**
/// - `drop`: Ignore new calls while busy (default)
/// - `enqueue`: Queue calls and execute sequentially
/// - `replace`: Cancel current and start new
/// - `keepLatest`: Execute current + latest only
///
/// **Example:**
/// ```dart
/// ConcurrentAsyncThrottledBuilder(
///   mode: ConcurrencyMode.enqueue,
///   onPressed: () async => await api.sendMessage(text),
///   builder: (context, callback, isLoading, pendingCount) {
///     return ElevatedButton(
///       onPressed: callback,
///       child: Text('Send ($pendingCount pending)'),
///     );
///   },
/// )
/// ```
class ConcurrentAsyncThrottledBuilder extends StatefulWidget {
  final ConcurrencyMode mode;
  final Future<void> Function()? onPressed;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final VoidCallback? onSuccess;
  final Duration? maxDuration;
  final bool debugMode;
  final String? name;
  final Widget Function(
    BuildContext context,
    VoidCallback? callback,
    bool isLoading,
    int pendingCount,
  ) builder;

  const ConcurrentAsyncThrottledBuilder({
    super.key,
    this.mode = ConcurrencyMode.drop,
    required this.onPressed,
    required this.builder,
    this.onError,
    this.onSuccess,
    this.maxDuration,
    this.debugMode = false,
    this.name,
  });

  @override
  State<ConcurrentAsyncThrottledBuilder> createState() =>
      _ConcurrentAsyncThrottledBuilderState();
}

class _ConcurrentAsyncThrottledBuilderState
    extends State<ConcurrentAsyncThrottledBuilder> {
  late ConcurrentAsyncThrottler _throttler;
  bool _isLoading = false;
  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _throttler = _createThrottler();
  }

  ConcurrentAsyncThrottler _createThrottler() => ConcurrentAsyncThrottler(
        mode: widget.mode,
        maxDuration: widget.maxDuration,
        debugMode: widget.debugMode,
        name: widget.name,
      );

  @override
  void didUpdateWidget(ConcurrentAsyncThrottledBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.maxDuration != widget.maxDuration) {
      // Waiting calls are dropped; a running one finishes on its own.
      _throttler.dispose();
      _throttler = _createThrottler();
      _isLoading = false;
      _pendingCount = 0;
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  Future<void> _handlePress() async {
    if (widget.onPressed == null) return;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _pendingCount = _throttler.pendingCount;
      });
    }

    try {
      final result = await _throttler.call(() async {
        await widget.onPressed!();
      });

      if (mounted) {
        setState(() {
          _isLoading = _throttler.isLocked;
          _pendingCount = _throttler.pendingCount;
        });
      }
      // A dropped call never ran, so it must not be reported as a success.
      if (result.isExecuted) widget.onSuccess?.call();
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _isLoading = _throttler.isLocked;
          _pendingCount = _throttler.pendingCount;
        });
      }
      // Without a handler it is an uncaught error, not a silent one.
      if (widget.onError == null) rethrow;
      widget.onError!(error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      widget.onPressed == null ? null : _handlePress,
      _isLoading,
      _pendingCount,
    );
  }
}

/// Debounced callback wrapper.
@Deprecated('Use DebouncedBuilder instead. Will be removed in 4.0.0')
class DebouncedCallback extends StatefulWidget {
  final VoidCallback? onChanged;
  final Duration? duration;
  final Widget Function(BuildContext context, VoidCallback? debouncedCallback)
      builder;

  const DebouncedCallback({
    super.key,
    required this.onChanged,
    required this.builder,
    this.duration,
  });

  @override
  State<DebouncedCallback> createState() => _DebouncedCallbackState();
}

class _DebouncedCallbackState extends State<DebouncedCallback> {
  late final Debouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _debouncer = Debouncer(duration: widget.duration);
  }

  @override
  void didUpdateWidget(DebouncedCallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.duration = widget.duration ?? Debouncer.defaultDuration;
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _debouncer.wrap(widget.onChanged));
  }
}

/// Throttled tap with ripple effect.
///
/// Blocks for a fixed [duration] and does not wait for async work: a request
/// slower than [duration] can be started twice. For payments, form submission
/// and other requests use [AsyncThrottledCallbackBuilder] instead.
///
/// **Example:**
/// ```dart
/// ThrottledInkWell(
///   onTap: () => handleTap(),
///   onLongPress: () => showMenu(),
///   child: MyButton(),
/// )
/// ```
class ThrottledInkWell extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final Duration? duration;
  final BorderRadius? borderRadius;
  final Color? splashColor;
  final Color? highlightColor;
  final InteractiveInkFeatureFactory? splashFactory;

  const ThrottledInkWell({
    super.key,
    required this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    required this.child,
    this.duration,
    this.borderRadius,
    this.splashColor,
    this.highlightColor,
    this.splashFactory,
  });

  @override
  State<ThrottledInkWell> createState() => _ThrottledInkWellState();
}

class _ThrottledInkWellState extends State<ThrottledInkWell> {
  late final Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = Throttler(duration: widget.duration);
  }

  @override
  void didUpdateWidget(ThrottledInkWell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _throttler.duration = widget.duration ?? Throttler.defaultDuration;
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _throttler.wrap(widget.onTap),
      onDoubleTap: _throttler.wrap(widget.onDoubleTap),
      onLongPress: _throttler.wrap(widget.onLongPress),
      borderRadius: widget.borderRadius,
      splashColor: widget.splashColor,
      highlightColor: widget.highlightColor,
      splashFactory: widget.splashFactory,
      child: widget.child,
    );
  }
}

/// Throttled tap without ripple.
@Deprecated('Use ThrottledGestureDetector instead. Will be removed in 4.0.0')
class ThrottledTapWidget extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final Duration? duration;
  final HitTestBehavior behavior;

  const ThrottledTapWidget({
    super.key,
    required this.onTap,
    required this.child,
    this.duration,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<ThrottledTapWidget> createState() => _ThrottledTapWidgetState();
}

class _ThrottledTapWidgetState extends State<ThrottledTapWidget> {
  late final Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = Throttler(duration: widget.duration);
  }

  @override
  void didUpdateWidget(ThrottledTapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _throttler.duration = widget.duration ?? Throttler.defaultDuration;
    }
  }

  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTap: _throttler.wrap(widget.onTap),
      child: widget.child,
    );
  }
}

/// Debounced tap (waits until user stops).
@Deprecated(
    'Use DebouncedBuilder with a GestureDetector instead. Will be removed in 4.0.0')
class DebouncedTapWidget extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final Duration? duration;
  final HitTestBehavior behavior;

  const DebouncedTapWidget({
    super.key,
    required this.onTap,
    required this.child,
    this.duration,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<DebouncedTapWidget> createState() => _DebouncedTapWidgetState();
}

class _DebouncedTapWidgetState extends State<DebouncedTapWidget> {
  late final Debouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _debouncer = Debouncer(duration: widget.duration);
  }

  @override
  void didUpdateWidget(DebouncedTapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _debouncer.duration = widget.duration ?? Debouncer.defaultDuration;
    }
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTap: _debouncer.wrap(widget.onTap),
      child: widget.child,
    );
  }
}
