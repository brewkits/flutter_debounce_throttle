## Unreleased

### Added
- `DebouncedQueryBuilder.withToken`: `onQuery` also gets a `CancellationToken`, to stop outdated requests instead of only ignoring their answers.
- `DebouncedQueryBuilder.onClear`: runs at once when the text is empty, and cancels the query.

## 3.1.1

### Documentation
- Updated pub.dev metadata: pointed `homepage` and `documentation` to the live demo at [brewkits.dev/flutter_debounce_throttle](https://brewkits.dev/flutter_debounce_throttle/), refined package description, and replaced the `ui` topic with `widgets`.

## 3.1.0

### Added
- `DebouncedTextField`: a `TextField` that calls `onChanged` once the user stops typing. Submitting runs a pending call at once. For a search that calls an API, keep using `DebouncedQueryBuilder`, which also ignores outdated answers.

### Documentation
- The README links a [live demo](https://brewkits.dev/flutter_debounce_throttle/).

## 3.0.1

- New README. No code changes.

## 3.0.0

See the [migration guide](https://github.com/brewkits/flutter_debounce_throttle/blob/main/MIGRATION_GUIDE.md#from-2x-to-30), and the changelog of `dart_debounce_throttle` for the core classes.

### Breaking
- `EventLimiterMixin.debounceAsync` returns a `DebounceResult` instead of `T?`, and `throttleAsync` a `ThrottlerResult`. **`if (result == null)` still compiles, but is never true.**
- Errors are no longer silent. Without `onError`, these report them as uncaught: `DebouncedQueryBuilder`, `AsyncThrottledCallbackBuilder`, `ConcurrentAsyncThrottledBuilder`, `AsyncDebouncedTextController` and the stream listeners.
- Removed, deprecated since 2.x: `cancelLimiter`, `cancelAllLimiters`, `AsyncDebouncedCallbackBuilder`.

### Added
- `EventLimiterMixin.disposeLimiters()`: like `cancelAll()`, but calls that arrive later are ignored. Use it in `dispose()`.

### Changed
- `isLimiterActive` and `activeLimitersCount` also count an async debounce whose action is running.
- Automatic cleanup keeps limiters that are still at work.

### Deprecated
Each of these does the same as another widget, and will be removed in 4.0.0:
- `ThrottledCallback`: use `ThrottledBuilder`.
- `DebouncedCallback`: use `DebouncedBuilder`.
- `AsyncThrottledCallback`: use `AsyncThrottledBuilder`.
- `AsyncDebouncedCallback`: use `DebouncedQueryBuilder`.
- `ThrottledTapWidget`: use `ThrottledGestureDetector`.
- `DebouncedTapWidget`: use `DebouncedBuilder` with a `GestureDetector`.

## 2.4.7

### Fixed
- `ThrottledGestureDetector`: skipped pan, drag and scale updates are merged into the next one, so dragged items no longer lag behind the finger.
- `DebouncedQueryBuilder` and `AsyncDebouncedTextController`: no longer stuck in the loading state when the result is `null`.
- `DebouncedTextController` and `AsyncDebouncedTextController`: no stale call after typing back to the last reported text; moving the cursor no longer restarts the delay.
- Widgets apply a changed `duration`, `maxDuration` or `mode` on rebuild.
- `StreamDebounceListener`: `null` events are delivered, and a pending event is dropped when the stream changes.
- `EventLimiterMixin`: a new `duration` for an existing ID is applied; the cleanup timer only runs above the threshold, so it no longer keeps disposed controllers alive; `cleanupInactive()` leaves running work alone.
- `ThrottledGestureDetector`: each gesture is now allowed or blocked as a whole. `onTap` fires when `onTapDown` is also set, and `onLongPressEnd` is always paired with `onLongPressStart`.
- `ThrottledGestureDetector`: changing `discreteDuration` or `continuousDuration` no longer throws `LateInitializationError`.
- `ConcurrentAsyncThrottledBuilder`: `onSuccess` is no longer called for dropped calls.
- `EventLimiterMixin.cancel(id)` unlocks throttled IDs instead of blocking them forever.

### Changed
- **Check your submit buttons:** `AsyncThrottledCallbackBuilder` now unlocks after an explicit `maxDuration`, even if `onPressed` is still running, so the action can be started a second time. It used to stay locked. Leave `maxDuration` out for payments and other requests that must not overlap.
- From `dart_debounce_throttle`: with an explicit `maxDuration`, `ConcurrentAsyncThrottler` (`enqueue`, `keepLatest`) starts the waiting call while a slow one is still running, and `Stream.debounce` emits a waiting value when the stream closes.
- `ThrottledGestureDetector`: the throttle window now starts when a gesture completes, a cancelled gesture does not start one, and each gesture kind has its own window.
- The minimum Flutter version is now declared as 3.29.0. Older versions never resolved, because `meta ^1.16.0` needs 3.29.

### Documentation
- Payment examples use `AsyncThrottledCallbackBuilder`, because `ThrottledInkWell` does not wait for async work.
- The search examples no longer show outdated results or notify a disposed controller.
- The GetX, Bloc and refresh-rate examples in the API docs were wrong and are corrected.
- Claims that nothing measured (benchmarks, "impossible to leak") are removed.
- New README and demos: the example app no longer shows outdated search results or protects payments with a fixed throttle.

## 2.4.6

### 🚀 New: Honest API — No Silent Failures

The core classes return `DebounceResult` and `ThrottlerResult`; see the
`dart_debounce_throttle` changelog.

> **Correction:** earlier versions of this entry said that `EventLimiterMixin.debounceAsync()`
> and `throttleAsync()` return these types. They do not: `debounceAsync()` returns `T?`, with
> `null` for a cancelled call.

### 🔧 Fixed

#### `EventLimiterMixin` — Background auto-cleanup (no more UI-thread stalls)
- Cleanup was previously synchronous and ran on every new limiter creation (O(n) on the UI thread).
- Now uses a `Timer.periodic` background timer (1-minute interval) — zero impact during normal usage.
- Timer starts on first limiter creation; cancelled in `cancelAll()` and `dispose()`.

#### `EventLimiterMixin` — Warning instead of assertion crash
- Exceeded limiter count (>100) previously called `assert(false)`, crashing debug builds unexpectedly.
- Now logs a structured warning via `EventLimiterLogger` and triggers background cleanup.

### 📦 Dependencies
- Updated `dart_debounce_throttle` to `^2.4.6`

## 2.4.4

**SEO & Polish** - Improved pub.dev description for better search ranking.

### What Changed
- Improved `description`: keyword-first — "Prevent button spam, debounce search, and fix memory leaks in Flutter..."
- Updated dependency: `dart_debounce_throttle` to `^2.4.4`

### No Breaking Changes

---

## 2.4.3

**Documentation & Discovery** - Improved pub.dev discoverability and README structure.

### 📚 Documentation
- Restructured README: 30-Second Start moved to the top for faster onboarding
- Expanded quick start with async and state management examples
- Moved competitor comparisons to the end (value-first content)
- Improved pub.dev `description` — keyword-first for better search ranking
- Updated `topics`: replaced `production` with `async` for better discoverability
- Added `## Which Package Should I Use?` section for new users

---

## 2.4.1

**Quality Improvements** - Applied dart fix and updated examples.

### 🔧 Fixed
- Applied dart fix auto-fixes (use_super_parameters, sized_box_for_whitespace)
- Fixed missing import in gesture_detector_demo.dart
- Updated example dependencies to use local path

### 📦 Dependencies
- Updated dependency: `dart_debounce_throttle` to `^2.4.1`

---

## 2.4.0

**New Widget** - ThrottledGestureDetector for preventing gesture spam.

### 🚀 New Features

#### ThrottledGestureDetector
- Drop-in replacement for `GestureDetector` with built-in throttling
- Supports all 40+ gesture callbacks (tap, long press, pan, scale, drag)
- Smart dual-throttle: discrete events (500ms) + continuous events (16ms for 60fps)
- Automatic lifecycle management

```dart
ThrottledGestureDetector(
  onTap: () => handleTap(),
  onLongPress: () => showMenu(),
  onPanUpdate: (details) => updatePosition(details.delta),
  child: MyWidget(),
)
```

### 📦 Added
- `ThrottledGestureDetector` widget
- 16 widget tests for gesture throttling
- Updated dependency: `dart_debounce_throttle` to `^2.4.0`

### 🔄 Migration
No breaking changes. All existing code works without modifications.

---

## 2.3.1

**Metadata** - Updated dependency to dart_debounce_throttle 2.3.1.

- Updated dart_debounce_throttle dependency to ^2.3.1

---

## 2.3.0

**Production-Safe Defaults** - Auto-cleanup enabled by default to prevent memory leaks.

- Default `limiterAutoCleanupTTL`: null → Duration(minutes: 10)
- Memory leaks from dynamic IDs now prevented automatically
- Enterprise-grade positioning and enhanced documentation
- Updated dependency to dart_debounce_throttle ^2.3.0
- Enhanced pub.dev SEO with production-safe keywords
- Added `meta` dependency for @visibleForTesting annotations

---

## 2.2.0

**Production Safety & Memory Management** - Enhanced error handling and automatic cleanup.

- TTL Auto-Cleanup for EventLimiterMixin
- Manual cleanup APIs (`cleanupInactive`, `cleanupUnused`)
- Error handling callbacks (`onError`) for all limiters
- Performance optimization (O(1) hash lookup)
- Updated dependency to dart_debounce_throttle ^2.2.0

---

## 2.1.1

**Documentation** - Align with dart_debounce_throttle v2.1.1 improvements.

- Update dependency to dart_debounce_throttle ^2.1.1
- Improved documentation and safety warnings
- See dart_debounce_throttle CHANGELOG for Stream extensions and other improvements

---

## 2.1.0

**Enhancement** - Safety improvements and better documentation.

- Add memory leak detection warning when EventLimiterMixin has >100 instances
- Add prominent documentation warning about manual cleanup for dynamic IDs
- Update dependency to dart_debounce_throttle ^2.1.0 (adds Stream extensions)

**Important:** When using dynamic IDs with EventLimiterMixin (e.g., `debounce('post_$postId', ...)`),
you must call `remove(id)` when items are deleted to prevent memory leaks.

---

## 2.0.0

**BREAKING CHANGE** - Core dependency renamed to follow Dart naming conventions.

### What Changed

The underlying core package has been renamed from `flutter_debounce_throttle_core` to `dart_debounce_throttle`.

### Impact

- If you only use `flutter_debounce_throttle`, update to `^2.0.0` - no code changes needed
- If you directly import the core package, update your imports (see migration guide below)

### Migration Guide

**If you import from `flutter_debounce_throttle` (most users):**

```yaml
# Update pubspec.yaml
dependencies:
  flutter_debounce_throttle: ^2.0.0  # Update version only
```

No code changes required - all exports work the same.

**If you directly import core package:**

```dart
// Before
import 'package:flutter_debounce_throttle_core/flutter_debounce_throttle_core.dart';

// After
import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
```

### No API Changes

All widgets, controllers, and functionality remain exactly the same.

---

## 1.1.1

**Documentation** - Enhanced README for better pub.dev presentation.

- Added badges (tests, coverage, license)
- Added comparison table vs easy_debounce
- Added 5-Second Start section
- Added Quality Assurance section
- Improved widget and mixin documentation

---

## 1.1.0

**Enterprise Features** - Advanced event limiting capabilities for production workloads.

Includes all features from `flutter_debounce_throttle_core` 1.1.0:

- **`RateLimiter`** - Token Bucket algorithm for burst-capable rate limiting
- **Duration extensions:** `300.ms`, `2.seconds`, `5.minutes`, `1.hours`
- **Callback extensions:** `myFunc.debounced(300.ms)`, `myFunc.throttled(500.ms)`
- **Debouncer leading/trailing edge:** Execute on first call and/or after pause
- **BatchThrottler `maxBatchSize`:** Prevent OOM with overflow strategies
- **ConcurrentAsyncThrottler `maxQueueSize`:** Limit queue in enqueue mode

All new features are backward compatible.

## 1.0.1

- Fix package description length to meet pub.dev requirements (60-180 chars)
- Add example Flutter app demonstrating debounce and throttle usage
- Update flutter_debounce_throttle_core dependency to ^1.0.1

## 1.0.0

**Enterprise Edition** - The Safe, Unified & Universal Event Limiter for Flutter & Dart.

Complete rewrite with modern API, monorepo architecture, and full server-side support. Ready for production use.

### 🎯 Highlights

- **Modern Callable Class API** - Call limiters like functions: `debouncer(() => ...)`
- **Pure Dart Core** - Works on Dart servers (Serverpod, Dart Frog, etc.)
- **Monorepo Structure** - Separate packages for core, flutter, and hooks
- **Zero Dependencies** - No external dependencies in core package
- **ID-based Limiting** - Multiple independent limiters with string IDs
- **Type-safe & Memory-safe** - Generic types, auto-dispose, mounted checks
- **143+ Tests** - Comprehensive test coverage
- **Backward Compatible** - Old APIs still work with deprecation notices

### 🏗️ Architecture

#### Monorepo Packages
- **`flutter_debounce_throttle_core`** - Pure Dart core (no Flutter deps)
- **`flutter_debounce_throttle`** - Flutter integration (widgets + mixin)
- **`flutter_debounce_throttle_hooks`** - Optional Flutter Hooks support

#### Import Strategy
```dart
// Flutter apps
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';

// Hooks (optional)
import 'package:flutter_debounce_throttle_hooks/flutter_debounce_throttle_hooks.dart';

// Pure Dart (Server/CLI)
import 'package:flutter_debounce_throttle_core/flutter_debounce_throttle_core.dart';
```

### ✨ New Features

#### 1. Callable Class Pattern
Classes can now be called like functions (Dart convention):

```dart
// AsyncDebouncer
final debouncer = AsyncDebouncer(duration: Duration(milliseconds: 300));
final result = await debouncer(() async => api.search(query));

// BatchThrottler
final batcher = BatchThrottler(duration: Duration(milliseconds: 100));
batcher(() => save('item1'));
batcher(() => save('item2'));
```

**Old API (deprecated but still works):**
- `AsyncDebouncer.run()` → Use `call()` or callable syntax
- `BatchThrottler.add()` → Use `call()` or callable syntax

#### 2. Improved Mixin API
Cleaner method names for EventLimiterMixin:

```dart
class MyController with EventLimiterMixin {
  void dispose() {
    cancel('search');  // NEW: Cancel specific limiter
    cancelAll();       // NEW: Cancel all limiters
    super.dispose();
  }
}
```

**Old API (deprecated but still works):**
- `cancelLimiter(id)` → Use `cancel(id)`
- `cancelAllLimiters()` → Use `cancelAll()`

#### 3. Widget Rename
Better naming for search/query widget:

```dart
DebouncedQueryBuilder<List<User>>(  // NEW name
  onQuery: (text) async => await search(text),  // NEW parameter name
  onResult: (users) => updateUI(users),         // NEW parameter name
  builder: (context, search, isLoading) => TextField(onChanged: search),
)
```

**Old API (deprecated but still works):**
- `AsyncDebouncedCallbackBuilder` → Use `DebouncedQueryBuilder`
- `onChanged` → Use `onQuery`
- `onSuccess` → Use `onResult`

#### 4. Environment-aware Logging

```dart
void main() {
  DebounceThrottleConfig.init(
    enableDebugLog: true,
    logLevel: LogLevel.debug,
    logHandler: (level, message, name, timestamp) {
      print('[$level] $message');
    },
  );
}

// Instance-level debug mode
final debouncer = Debouncer(
  debugMode: true,
  name: 'SearchDebouncer',
);
// Output: [SearchDebouncer] Debounce executed after 305ms
```

#### 5. Server-Side Support
Pure Dart Core works on servers without Flutter:

```dart
// example/server_demo/server_example.dart
import 'package:flutter_debounce_throttle_core/flutter_debounce_throttle_core.dart';

class LogBatchingService {
  final _debouncer = Debouncer(duration: Duration(seconds: 1));

  void log(String message) {
    _pendingLogs.add(message);
    _debouncer(() {
      writeToDB(_pendingLogs);
      _pendingLogs.clear();
    });
  }
}
```

Run with: `dart run example/server_demo/server_example.dart`

### 📦 Core Limiters (Pure Dart)

All limiters work in both Flutter and pure Dart environments:

- **`Throttler`** - Execute immediately, block subsequent calls for duration
- **`Debouncer`** - Delay execution until pause in calls
- **`AsyncDebouncer`** - Async debounce with cancellation support (NEW: callable)
- **`AsyncThrottler`** - Lock-based async throttle with timeout
- **`HighFrequencyThrottler`** - Optimized for 60fps events (scroll, mouse)
- **`BatchThrottler`** - Batch multiple operations (NEW: callable)
- **`ConcurrentAsyncThrottler`** - 4 concurrency modes (drop, enqueue, replace, keepLatest)
- **`ThrottleDebouncer`** - Combined leading + trailing edge execution

### 🎨 Flutter Widgets

- **`ThrottledBuilder`** - Universal throttle wrapper widget
- **`ThrottledInkWell`** - Material button with built-in throttle
- **`DebouncedBuilder`** - Debounce wrapper widget
- **`DebouncedQueryBuilder`** - Async query with loading state (NEW: renamed from AsyncDebouncedCallbackBuilder)
- **`AsyncThrottledBuilder`** - Async throttle with loading state
- **`AsyncDebouncedBuilder`** - Async debounce with loading state
- **`ConcurrentAsyncThrottledBuilder`** - Concurrency modes widget

### 🌊 Stream Listeners

- **`StreamSafeListener`** - Auto-cancel stream subscription on dispose
- **`StreamDebounceListener`** - Debounce stream events
- **`StreamThrottleListener`** - Throttle stream events

### ⌨️ Text Controllers

- **`DebouncedTextController`** - TextField controller with debouncing
- **`AsyncDebouncedTextController`** - Async search controller with loading state

### 🎛️ State Management

- **`EventLimiterMixin`** - ID-based limiters for any controller
  - Works with Provider, GetX, Bloc, MobX, Riverpod
  - NEW: `cancel(id)` and `cancelAll()` methods
  - Methods: `debounce()`, `throttle()`, `debounceAsync()`, `throttleAsync()`

### 🪝 Flutter Hooks (Optional Package)

- **`useDebouncer`** - Hook for Debouncer instance
- **`useThrottler`** - Hook for Throttler instance
- **`useAsyncDebouncer`** - Hook for AsyncDebouncer instance
- **`useAsyncThrottler`** - Hook for AsyncThrottler instance
- **`useDebouncedCallback`** - Hook for debounced callback
- **`useThrottledCallback`** - Hook for throttled callback
- **`useDebouncedValue`** - Hook for debounced value
- **`useThrottledValue`** - Hook for throttled value

### ⚙️ Configuration

```dart
DebounceThrottleConfig.init(
  enableDebugLog: true,
  logLevel: LogLevel.debug,
  logHandler: (level, message, name, timestamp) {
    // Custom logging
  },
);
```

**Log Levels:** `none`, `error`, `warning`, `info`, `debug`

### 📚 Documentation

- **[Migration Guide](MIGRATION_GUIDE.md)** - Migrate from easy_debounce, manual Timer, rxdart
- **[Master Plan](MASTER_PLAN_FINAL_REPORT.md)** - Complete project documentation
- **[Server Demo](example/server_demo/server_example.dart)** - Pure Dart examples
- **[Example App](example/)** - 5 interactive demos
- **143+ Tests** - Comprehensive test coverage

### 🔄 Migration from Old API

All old APIs still work but are deprecated. Update at your convenience:

```dart
// AsyncDebouncer
await debouncer.run(() async => ...)  // Old (deprecated)
await debouncer(() async => ...)       // New (callable)

// BatchThrottler
batcher.add(() => ...)  // Old (deprecated)
batcher(() => ...)      // New (callable)

// EventLimiterMixin
cancelLimiter('id')      // Old (deprecated)
cancel('id')             // New

cancelAllLimiters()      // Old (deprecated)
cancelAll()              // New

// Widgets
AsyncDebouncedCallbackBuilder  // Old (deprecated)
DebouncedQueryBuilder          // New
```

See [Migration Guide](MIGRATION_GUIDE.md) for detailed examples.

### 🎯 Quality Metrics

- ✅ **143+ tests** - All passing
- ✅ **Zero dependencies** - Core package has no external deps
- ✅ **Type-safe** - Generic types, no dynamic
- ✅ **Memory-safe** - Auto-dispose, mounted checks
- ✅ **Static analysis clean** - No issues
- ✅ **Server-ready** - Pure Dart Core proven working

### 📊 Package Sizes

- `flutter_debounce_throttle_core` - ~30KB (pure Dart)
- `flutter_debounce_throttle` - ~50KB (includes widgets)
- `flutter_debounce_throttle_hooks` - ~10KB (hooks only)

### 🙏 Acknowledgments

This release represents a complete Enterprise Edition rewrite with modern APIs, comprehensive testing, and production-grade architecture. Special thanks to all contributors and early adopters.
