// Pure Dart - no Flutter dependencies.
//
// Limiters looked up by ID: the engine behind the Flutter mixin and the
// Riverpod controller.

import 'dart:async';

import 'async_debouncer.dart';
import 'async_throttler.dart';
import 'config.dart';
import 'debouncer.dart';
import 'logger.dart';
import 'throttler.dart';
import 'throttler_result.dart';

/// Debounces and throttles by ID, creating each limiter on first use.
///
/// Works in any Dart program. In Flutter, `EventLimiterMixin` adds the same
/// methods to your own class.
///
/// ```dart
/// final limiters = EventLimiterGroup();
///
/// limiters.debounce('search', () => search(text));
/// limiters.throttle('refresh', refresh, duration: Duration(seconds: 1));
///
/// limiters.dispose();
/// ```
///
/// Limiters of different kinds with the same ID are independent.
///
/// **IDs built from data** (`'like_$postId'`) add a limiter each. Call [remove]
/// when the item goes away. As a safety net, once there are more than
/// [DebounceThrottleConfig.limiterAutoCleanupThreshold] limiters, those that
/// are idle and unused for [DebounceThrottleConfig.limiterAutoCleanupTTL] are
/// removed.
class EventLimiterGroup {
  /// Creates a group. [name] identifies it in log messages.
  EventLimiterGroup({this.name});

  /// Identifies this group in log messages.
  final String? name;

  static const _cleanupInterval = Duration(minutes: 1);
  static const _warningCount = 100;

  final _debouncers = _LimiterMap<Debouncer>(
    isActive: (d) => d.isPending,
    dispose: (d) => d.dispose(),
  );
  final _throttlers = _LimiterMap<Throttler>(
    isActive: (t) => t.isThrottled,
    dispose: (t) => t.dispose(),
  );
  final _asyncDebouncers = _LimiterMap<AsyncDebouncer>(
    isActive: (d) => d.isPending || d.isExecuting,
    dispose: (d) => d.dispose(),
  );
  final _asyncThrottlers = _LimiterMap<AsyncThrottler>(
    isActive: (t) => t.isLocked,
    dispose: (t) => t.dispose(),
  );

  late final List<_LimiterMap<Object>> _all = [
    _debouncers,
    _throttlers,
    _asyncDebouncers,
    _asyncThrottlers,
  ];

  Timer? _cleanupTimer;
  bool _disposed = false;

  /// Whether [dispose] was called. Calls made after that are ignored.
  bool get isDisposed => _disposed;

  /// Runs [action] once [duration] has passed without another call for [id].
  ///
  /// A [duration] passed for an existing ID applies from this call on; omit it
  /// to keep the current one.
  void debounce(String id, void Function() action, {Duration? duration}) {
    if (_disposed) return;
    final limiter = _obtain(_debouncers, id, Debouncer.new);
    if (duration != null) limiter.duration = duration;
    limiter.call(action);
  }

  /// Runs [action] at once, then ignores calls for [id] during [duration].
  void throttle(String id, void Function() action, {Duration? duration}) {
    if (_disposed) return;
    final limiter = _obtain(_throttlers, id, Throttler.new);
    if (duration != null) limiter.duration = duration;
    limiter.call(action);
  }

  /// Runs [action] once [duration] has passed without another call for [id].
  ///
  /// The result tells a call replaced by a newer one from one whose [action]
  /// returned `null`.
  Future<DebounceResult<T>> debounceAsync<T>(
    String id,
    Future<T> Function() action, {
    Duration? duration,
  }) {
    if (_disposed) return Future.value(DebounceResult<T>.cancelled());
    final limiter = _obtain(_asyncDebouncers, id, AsyncDebouncer.new);
    if (duration != null) limiter.duration = duration;
    return limiter.call(action);
  }

  /// Runs [action] unless one is already running for [id].
  ///
  /// A call made while locked returns [ThrottlerResult.dropped] at once. After
  /// [maxDuration] the lock opens even if the action is still running.
  Future<ThrottlerResult> throttleAsync(
    String id,
    Future<void> Function() action, {
    Duration? maxDuration,
  }) {
    if (_disposed) return Future.value(const ThrottlerResult.dropped());
    final limiter = _obtain(_asyncThrottlers, id, AsyncThrottler.new);
    if (maxDuration != null) limiter.maxDuration = maxDuration;
    return limiter.call(action);
  }

  T _obtain<T extends Object>(
    _LimiterMap<T> map,
    String id,
    T Function() create,
  ) {
    final isNew = !map.contains(id);
    final limiter = map.obtain(id, create);
    if (isNew) _checkCount();
    return limiter;
  }

  /// Cancels pending work for [id] and unlocks it, but keeps the limiters.
  void cancel(String id) {
    _debouncers[id]?.cancel();
    _throttlers[id]?.cancel();
    _asyncDebouncers[id]?.cancel();
    _asyncThrottlers[id]?.reset();
  }

  /// Cancels pending work for [id] and forgets its limiters.
  void remove(String id) {
    for (final map in _all) {
      map.remove(id);
    }
  }

  /// Cancels all pending work and forgets all limiters.
  ///
  /// The group stays usable: a later call creates a new limiter. Use [dispose]
  /// when the owner goes away.
  void cancelAll() {
    _stopCleanupTimer();
    for (final map in _all) {
      map.removeWhere((_) => true);
    }
  }

  /// Cancels everything and ignores all later calls, for example from a
  /// request that finishes after its page was closed.
  void dispose() {
    _disposed = true;
    cancelAll();
  }

  /// Whether a limiter for [id] is waiting, running or locked.
  bool isActive(String id) => _all.any((map) => map.isActiveId(id));

  /// How many limiters are waiting, running or locked.
  int get activeCount => _all.fold(0, (sum, map) => sum + map.activeCount);

  /// How many limiters exist, active or not.
  int get totalCount => _all.fold(0, (sum, map) => sum + map.length);

  /// Removes every limiter that is not active. Returns how many.
  int cleanupInactive() => _removeWhere((entry) => !entry.isActive);

  /// Removes every limiter not called for longer than [inactivityPeriod], even
  /// if its last call is still waiting or running. Returns how many.
  int cleanupUnused(Duration inactivityPeriod) {
    final now = DateTime.now();
    return _removeWhere(
      (entry) => now.difference(entry.lastUsed) > inactivityPeriod,
    );
  }

  int _removeWhere(bool Function(_Entry<Object>) test) =>
      _all.fold(0, (sum, map) => sum + map.removeWhere(test));

  void _checkCount() {
    final count = totalCount;
    if (count > _warningCount) {
      EventLimiterLogger.warning(
        '${name ?? 'EventLimiterGroup'} has over $_warningCount limiter '
        'instances ($count). This may indicate a memory leak from dynamic IDs '
        '(e.g., "post_\$postId"). Call remove(id) when items are deleted, or '
        'configure limiterAutoCleanupTTL.',
        name: name ?? 'EventLimiterGroup',
      );
    }

    // Only when there is something to clean up: the timer keeps this object
    // reachable, so it must not run for ordinary owners with a few IDs.
    final config = DebounceThrottleConfig.config;
    if (_cleanupTimer == null &&
        config.limiterAutoCleanupTTL != null &&
        count > config.limiterAutoCleanupThreshold) {
      _cleanupTimer = Timer.periodic(_cleanupInterval, (_) => autoCleanup());
    }
  }

  /// Applies the configured automatic cleanup now.
  ///
  /// This runs once a minute while there are more limiters than the threshold,
  /// so calling it yourself is rarely needed. Active limiters are kept.
  void autoCleanup() {
    final config = DebounceThrottleConfig.config;
    final ttl = config.limiterAutoCleanupTTL;
    if (ttl != null && totalCount > config.limiterAutoCleanupThreshold) {
      final now = DateTime.now();
      _removeWhere(
        (entry) => !entry.isActive && now.difference(entry.lastUsed) > ttl,
      );
    }
    if (ttl == null || totalCount <= config.limiterAutoCleanupThreshold) {
      _stopCleanupTimer();
    }
  }

  void _stopCleanupTimer() {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
  }
}

class _Entry<T extends Object> {
  _Entry(this.limiter, this._isActive);

  final T limiter;
  final bool Function(T) _isActive;
  DateTime lastUsed = DateTime.now();

  bool get isActive => _isActive(limiter);
}

/// The limiters of one kind, by ID.
class _LimiterMap<T extends Object> {
  _LimiterMap({
    required bool Function(T) isActive,
    required void Function(T) dispose,
  })  : _isActive = isActive,
        _dispose = dispose;

  final bool Function(T) _isActive;
  final void Function(T) _dispose;
  final Map<String, _Entry<T>> _entries = {};

  T? operator [](String id) => _entries[id]?.limiter;

  bool contains(String id) => _entries.containsKey(id);

  T obtain(String id, T Function() create) {
    final entry = _entries[id] ??= _Entry(create(), _isActive);
    entry.lastUsed = DateTime.now();
    return entry.limiter;
  }

  int get length => _entries.length;

  int get activeCount => _entries.values.where((e) => e.isActive).length;

  bool isActiveId(String id) => _entries[id]?.isActive ?? false;

  void remove(String id) {
    final entry = _entries.remove(id);
    if (entry != null) _dispose(entry.limiter);
  }

  int removeWhere(bool Function(_Entry<T>) test) {
    final ids = [
      for (final MapEntry(:key, :value) in _entries.entries)
        if (test(value)) key,
    ];
    ids.forEach(remove);
    return ids.length;
  }
}
