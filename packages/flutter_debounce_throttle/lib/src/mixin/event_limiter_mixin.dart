// Mixin for State Management integration (Provider, GetX, Bloc, etc.)
// Works with dart_debounce_throttle.

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:meta/meta.dart';

/// Mixin for adding event limiting to Controllers/ViewModels.
///
/// Works with any class: ChangeNotifier, GetxController, Cubit, MobX Store,
/// and even Dart Server controllers.
///
/// Auto-cleanup is enabled by default with a 10-minute TTL
/// to prevent memory leaks when using dynamic IDs. Limiters unused for 10+ minutes
/// are automatically removed when count exceeds 100.
///
/// To disable: `DebounceThrottleConfig.init(limiterAutoCleanupTTL: null)`
/// To customize: `DebounceThrottleConfig.init(limiterAutoCleanupTTL: Duration(minutes: 5))`
///
/// **Important:** Use static IDs for limiters. If you use dynamic IDs like
/// `debounce('post_$postId')`, you have several cleanup options:
/// 1. Call [remove] manually when items are deleted
/// 2. Enable auto-cleanup via global config (see [DebounceThrottleConfig])
/// 3. Call [cleanupInactive] or [cleanupUnused] periodically
///
/// **Memory Management with Dynamic IDs:**
/// ```dart
/// // AUTO-CLEANUP IS ENABLED BY DEFAULT (10 minutes TTL, 100 limiter threshold)
/// // No configuration needed for basic protection!
///
/// // Optional: Customize the TTL and threshold
/// void main() {
///   DebounceThrottleConfig.init(
///     limiterAutoCleanupTTL: Duration(minutes: 5),     // Faster cleanup
///     limiterAutoCleanupThreshold: 50,                 // More aggressive threshold
///   );
///   runApp(MyApp());
/// }
///
/// // Optional: Disable auto-cleanup entirely (not recommended)
/// void main() {
///   DebounceThrottleConfig.init(
///     limiterAutoCleanupTTL: null,  // Disable (manual cleanup required!)
///   );
///   runApp(MyApp());
/// }
///
/// // Option 2: Manual cleanup in controller lifecycle
/// class InfiniteScrollController extends GetxController with EventLimiterMixin {
///   late final Timer _cleanup;
///
///   @override
///   void onInit() {
///     super.onInit();
///     _cleanup = Timer.periodic(
///       Duration(minutes: 5),
///       (_) => cleanupInactive(),
///     );
///   }
///
///   @override
///   void onClose() {
///     _cleanup.cancel();
///     disposeLimiters();
///     super.onClose();
///   }
/// }
///
/// // Option 3: Explicit removal when items are deleted
/// void onPostDeleted(String postId) {
///   remove('like_$postId');  // Clean up specific limiter
/// }
/// ```
///
/// **Example with Provider:**
/// ```dart
/// class SearchProvider extends ChangeNotifier with EventLimiterMixin {
///   List<User> _results = [];
///   bool _isLoading = false;
///
///   Future<void> onSearch(String text) async {
///     _isLoading = true;
///     notifyListeners();
///
///     final result = await debounceAsync('search', () => api.search(text));
///     if (result.isCancelled) return; // a newer search took over, or disposed
///     _results = result.value!;
///     _isLoading = false;
///     notifyListeners();
///   }
///
///   @override
///   void dispose() {
///     disposeLimiters(); // IMPORTANT: Always call this!
///     super.dispose();
///   }
/// }
/// ```
///
/// **Example with GetX:**
/// ```dart
/// class SearchController extends GetxController with EventLimiterMixin {
///   final results = <User>[].obs;
///   final isLoading = false.obs;
///
///   Future<void> onSearch(String text) async {
///     isLoading.value = true;
///     final result = await debounceAsync('search', () => api.search(text));
///     if (result.isCancelled) return; // a newer search took over, or closed
///     results.value = result.value!;
///     isLoading.value = false;
///   }
///
///   @override
///   void onClose() {
///     disposeLimiters();
///     super.onClose();
///   }
/// }
/// ```
///
/// **Example with Bloc:**
/// ```dart
/// class SearchBloc extends Bloc<SearchEvent, SearchState> with EventLimiterMixin {
///   SearchBloc() : super(SearchInitial()) {
///     on<SearchQueryChanged>(_onQueryChanged);
///   }
///
///   // Awaited, because emit() must not be used after the handler returns.
///   Future<void> _onQueryChanged(SearchQueryChanged event, Emitter emit) async {
///     emit(SearchLoading());
///     final result = await debounceAsync(
///       'search',
///       () => api.search(event.query),
///     );
///     result.whenSuccess((users) => emit(SearchLoaded(users)));
///   }
///
///   @override
///   Future<void> close() {
///     disposeLimiters();
///     return super.close();
///   }
/// }
/// ```
///
/// **Example on Dart Server (Serverpod):**
/// ```dart
/// class RateLimitedService with EventLimiterMixin {
///   void processRequest(String data) {
///     throttle('api-call', () {
///       externalApi.call(data);
///     }, duration: Duration(seconds: 1));
///   }
///
///   void batchLog(String message) {
///     debounce('log', () {
///       database.insertLogs(_pendingLogs);
///       _pendingLogs.clear();
///     }, duration: Duration(seconds: 1));
///     _pendingLogs.add(message);
///   }
///
///   void shutdown() {
///     disposeLimiters();
///   }
/// }
/// ```
mixin EventLimiterMixin {
  final EventLimiterGroup _limiters =
      EventLimiterGroup(name: 'EventLimiterMixin');

  /// Debounce a callback by ID.
  ///
  /// Delays execution until no calls for [duration].
  /// Cancels previous pending call for this ID. A [duration] passed for an
  /// existing ID applies from this call on; omit it to keep the current one.
  void debounce(String id, void Function() action, {Duration? duration}) =>
      _limiters.debounce(id, action, duration: duration);

  /// Throttle a callback by ID.
  ///
  /// Executes immediately, then blocks for [duration].
  void throttle(String id, void Function() action, {Duration? duration}) =>
      _limiters.throttle(id, action, duration: duration);

  /// Async debounce by ID.
  ///
  /// The result tells a call replaced by a newer one from one whose [action]
  /// returned `null`.
  Future<DebounceResult<T>> debounceAsync<T>(
    String id,
    Future<T> Function() action, {
    Duration? duration,
  }) =>
      _limiters.debounceAsync(id, action, duration: duration);

  /// Async throttle by ID.
  ///
  /// Locks during execution. A call made while locked returns
  /// [ThrottlerResult.dropped] at once.
  Future<ThrottlerResult> throttleAsync(
    String id,
    Future<void> Function() action, {
    Duration? maxDuration,
  }) =>
      _limiters.throttleAsync(id, action, maxDuration: maxDuration);

  /// Cancel a specific limiter by ID (keeps the limiter instance).
  ///
  /// Example: `cancel('search')` to cancel search debouncer.
  void cancel(String id) => _limiters.cancel(id);

  /// Remove and dispose a limiter by ID.
  ///
  /// Use this when using dynamic IDs (e.g., `'post_$postId'`) to prevent
  /// memory leaks. Unlike [cancel], this also forgets the limiter.
  ///
  /// ```dart
  /// // When item is removed from infinite scroll list
  /// void onItemRemoved(String postId) {
  ///   remove('like_$postId');
  /// }
  /// ```
  void remove(String id) => _limiters.remove(id);

  /// Cancel all limiters. A later call starts a new one.
  ///
  /// In `dispose()`, `close()` or `onClose()` prefer [disposeLimiters], which
  /// also ignores calls that still arrive afterwards.
  void cancelAll() => _limiters.cancelAll();

  /// Cancel all limiters and ignore every later call.
  ///
  /// Call this in `dispose()`, `close()` or `onClose()`. Without it, a request
  /// that finishes late could start a new timer on a disposed object. Ignored
  /// async calls report `cancelled` or `dropped`.
  void disposeLimiters() => _limiters.dispose();

  /// Check if a limiter is active: waiting, running or locked.
  bool isLimiterActive(String id) => _limiters.isActive(id);

  /// Get count of active limiters (waiting, running or locked).
  int get activeLimitersCount => _limiters.activeCount;

  /// Get total count of all limiter instances (active + inactive).
  ///
  /// Useful for monitoring memory usage with dynamic IDs.
  int get totalLimitersCount => _limiters.totalCount;

  /// Remove all limiters that are not active. Returns how many.
  int cleanupInactive() => _limiters.cleanupInactive();

  /// Remove limiters not called for longer than [inactivityPeriod], even if
  /// their last call is still waiting or running. Returns how many.
  int cleanupUnused(Duration inactivityPeriod) =>
      _limiters.cleanupUnused(inactivityPeriod);

  /// Visible for testing: Manually trigger auto-cleanup (bypasses the periodic timer).
  @visibleForTesting
  void triggerAutoCleanup() => _limiters.autoCleanup();
}
