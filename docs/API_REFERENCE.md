# API Reference

The main classes with examples. Full signatures are in the [API docs on pub.dev](https://pub.dev/documentation/flutter_debounce_throttle/latest/).

---

## Table of Contents

- [Basic Limiters](#basic-limiters)
  - [Throttler](#throttler)
  - [Debouncer](#debouncer)
- [Async Limiters](#async-limiters)
  - [AsyncDebouncer](#asyncdebouncer)
  - [AsyncThrottler](#asyncthrottler)
- [Advanced Limiters](#advanced-limiters)
  - [ConcurrentAsyncThrottler](#concurrentasyncthrottler)
  - [HighFrequencyThrottler](#highfrequencythrottler)
  - [BatchThrottler](#batchthrottler)
  - [RateLimiter](#ratelimiter)
- [Flutter Widgets](#flutter-widgets)
- [Flutter Hooks](#flutter-hooks)
- [Extensions](#extensions)
- [State Management Mixin](#state-management-mixin)

---

## Basic Limiters

### Throttler

Execute immediately, block subsequent calls for duration.

```dart
final throttler = Throttler(duration: Duration(milliseconds: 500));

// Execute immediately, block for 500ms
throttler.call(() => print('Executed!'));
throttler.call(() => print('Blocked!'));

// Wrap as VoidCallback
final onPressed = throttler.wrap(() => submit());

// Cleanup
throttler.dispose();
```

### Debouncer

Delay execution until pause in calls.

```dart
final debouncer = Debouncer(duration: Duration(milliseconds: 300));

// Delays execution until 300ms pause
debouncer.call(() => search(query));
debouncer.call(() => search(query)); // Resets timer
// Only last call executes after 300ms

// Run something now and drop the pending call
debouncer.flush(() => search(query));

// Cancel pending
debouncer.cancel();

// Cleanup
debouncer.dispose();
```

#### Leading/Trailing Edge

```dart
// Default: trailing edge only (standard debounce)
final searchDebouncer = Debouncer(
  duration: Duration(milliseconds: 300),
  trailing: true,  // Execute after pause (default)
);

// Leading edge: execute immediately on first call
final buttonDebouncer = Debouncer(
  duration: Duration(milliseconds: 300),
  leading: true,   // Execute immediately
  trailing: false, // Don't execute after pause
);

// Both edges (like lodash _.debounce)
final hybridDebouncer = Debouncer(
  duration: Duration(milliseconds: 300),
  leading: true,   // Execute immediately on first call
  trailing: true,  // Also execute after pause if new calls came
);
```

| Mode | First Call | During Debounce | After Pause |
|------|-----------|-----------------|-------------|
| `trailing: true` (default) | Waits | Resets timer | Executes |
| `leading: true, trailing: false` | Executes | Skipped, resets timer | - |
| `leading + trailing` | Executes | Resets timer | Executes (if new calls) |

---

## Async Limiters

### AsyncDebouncer

```dart
final debouncer = AsyncDebouncer(duration: Duration(milliseconds: 300));

// Callable class pattern
final result = await debouncer(() => api.search(query));

result.when(
  onSuccess: (users) => updateUI(users),
  onCancelled: () {}, // a newer call took over
);
```

`callWithToken` also passes a `CancellationToken`, which is cancelled when a newer call, `cancel()` or `dispose()` takes over. Connect it to your HTTP client to stop the request:

```dart no-check
final result = await debouncer.callWithToken((token) {
  final dioToken = CancelToken(); // from dio
  token.onCancel(dioToken.cancel);
  return dio.get('/search', cancelToken: dioToken);
});
```

#### DebounceResult

A cancelled call and an action that returned `null` are different results:

```dart
final result = await asyncDebouncer(() => api.findUser(id));
if (result.isCancelled) return;

// May be null: user not found
showUser(result.value);
```

**DebounceResult properties:**
- `isCancelled` - true if operation was cancelled
- `isSuccess` - true if operation completed (not cancelled)
- `value` - the result value (may be null even if successful)

### AsyncThrottler

```dart
final throttler = AsyncThrottler(maxDuration: Duration(seconds: 5));

// Lock until the async operation completes (or the timeout is reached).
// A dropped call returns at once.
final result = await throttler.call(() => api.submit(data));
result.whenDropped(() => showBusy());

// Check if currently locked
if (throttler.isLocked) {
  showLoading();
}
```

> `maxDuration` (15 seconds by default) unlocks the throttler, but does not stop the action. A second call can then overlap with the first. Put a timeout on the request itself if that must not happen.

---

## Advanced Limiters

### ConcurrentAsyncThrottler

Handle concurrent async operations with 4 modes:

```dart
final throttler = ConcurrentAsyncThrottler(
  mode: ConcurrencyMode.replace,
  maxDuration: Duration(seconds: 10),
);

throttler.call(() async => await fetchData());
```

| Mode | Behavior |
|------|----------|
| `drop` | Ignore new calls while busy |
| `enqueue` | Queue and execute in order, one at a time |
| `replace` | Start the new call; the current one gets a cancelled token but runs on |
| `keepLatest` | Finish the current call, then run only the latest waiting one |

With an explicit `maxDuration`, `enqueue` and `keepLatest` start the waiting call when the running one exceeds it, so the two can overlap. Without one, `enqueue` always waits; the other modes unlock after 15 seconds.

`call()` returns a `ThrottlerResult`:

```dart
final result = await concurrentThrottler.call(() => api.submit(data));
result.when(
  onExecuted: () => showSuccess(),
  onDropped: () => showBusy(),
);
```

#### maxQueueSize

```dart
final chatSender = ConcurrentAsyncThrottler(
  mode: ConcurrencyMode.enqueue,
  maxDuration: Duration(seconds: 30),
  maxQueueSize: 10,
  queueOverflowStrategy: QueueOverflowStrategy.dropOldest,
);

// QueueOverflowStrategy options:
// - dropNewest: Reject new calls when queue is full (default)
// - dropOldest: Remove oldest queued call to make room
```

### HighFrequencyThrottler

Optimized for high-frequency events (scroll, mouse move):

```dart
final throttler = HighFrequencyThrottler(
  duration: Duration(milliseconds: 16), // 60fps
);

// Uses DateTime comparison instead of Timer
scrollController.addListener(() {
  throttler.call(() => updateUI());
});
```

### BatchThrottler

Batch multiple operations into single execution:

```dart
final batcher = BatchThrottler(
  duration: Duration(milliseconds: 100),
  onBatchExecute: (actions) {
    for (final action in actions) {
      action();
    }
  },
);

batcher(() => save('item1'));
batcher(() => save('item2'));
batcher(() => save('item3'));
// After 100ms: executes all 3 actions in batch
```

The actions are plain callbacks without a return value. To send data in one request, let them fill a list, as in [Analytics batching](BEST_PRACTICES.md#analytics-batching).

#### maxWait

`duration` restarts on every call. Set `maxWait` so that a batch is also flushed while calls keep coming:

```dart
final batcher = BatchThrottler(
  duration: 1.seconds,
  maxWait: 5.seconds,
  onBatchExecute: (actions) { /* ... */ },
);
```

#### maxBatchSize

```dart
final batcher = BatchThrottler(
  duration: Duration(milliseconds: 500),
  maxBatchSize: 5,
  overflowStrategy: BatchOverflowStrategy.dropOldest,
  onBatchExecute: (actions) { /* ... */ },
);

// BatchOverflowStrategy options:
// - dropOldest: Remove oldest item when full
// - dropNewest: Reject new item when full
// - flushAndAdd: Flush immediately, then add new item
```

### RateLimiter

Token Bucket algorithm for burst-capable rate limiting:

```dart
final limiter = RateLimiter(
  maxTokens: 10,           // Burst capacity
  refillRate: 2,           // 2 tokens per interval
  refillInterval: Duration(seconds: 1),
);

// Check before calling
if (limiter.tryAcquire()) {
  await api.call();
} else {
  showRateLimitError();
}

// Or use with callback
final executed = limiter.call(() => api.submit(data));

// Async version
final result = await limiter.callAsync(() async => await api.getData());

// Check status
print('Available: ${limiter.availableTokens}');
print('Time until next: ${limiter.timeUntilNextToken}');
```

### DistributedRateLimiter

The same bucket, shared by several servers. For Redis, take the store from `dart_debounce_throttle_redis`:

```dart
final limiter = DistributedRateLimiter(
  key: 'user:$id',
  store: AsyncInMemoryRateLimiterStore(), // for tests; RedisRateLimiterStore
  maxTokens: 100,
  refillRate: 10,
  refillInterval: 1.seconds,
  onStoreFailure: StoreFailurePolicy.deny, // default: allow
);

if (!await limiter.tryAcquire()) {
  final retryAfter = await limiter.timeUntilNextToken;
  log.warn('try again in $retryAfter');
}
```

---

## Flutter Widgets

### ThrottledBuilder

```dart
ThrottledBuilder(
  duration: Duration(milliseconds: 500),
  builder: (context, throttle) => ElevatedButton(
    onPressed: throttle(() => submit()),
    child: Text('Submit'),
  ),
)
```

### ThrottledInkWell

```dart
ThrottledInkWell(
  duration: Duration(milliseconds: 500),
  onTap: () => navigate(),
  child: ListTile(title: Text('Go to Details')),
)
```

### DebouncedBuilder

```dart
DebouncedBuilder(
  duration: Duration(milliseconds: 300),
  builder: (context, debounce) => TextField(
    onChanged: (text) => debounce(() => validate(text))?.call(),
  ),
)
```

### DebouncedTextField

A `TextField` that calls `onChanged` once the user stops typing. Use it to filter a list or validate input.

```dart
DebouncedTextField(
  duration: Duration(milliseconds: 300),
  onChanged: (text) => setState(() => filterText = text),
  decoration: InputDecoration(labelText: 'Filter'),
)
```

- Submitting runs a pending `onChanged` first, then `onSubmitted`.
- Changes made through the `controller` do not call `onChanged`, as with `TextField`.
- A pending call is dropped when the widget is removed.
- For a search that calls an API, use `DebouncedQueryBuilder`: it also ignores outdated answers.

### DebouncedQueryBuilder

```dart
DebouncedQueryBuilder<List<User>>(
  duration: Duration(milliseconds: 300),
  onQuery: (query) async => await searchUsers(query),
  onResult: (users) => setState(() => _users = users),
  onError: (error, stackTrace) => showError(error),
  builder: (context, search, isLoading) => Column(
    children: [
      TextField(onChanged: search),
      if (isLoading) LinearProgressIndicator(),
    ],
  ),
)
```

- `isLoading` is true from the first keystroke, so you can also use it to dim the old results.
- `onClear` runs at once when the text is empty, and cancels the query. Without it, an empty text is a query like any other. `controller.clear()` does not trigger `onChanged`, so a clear button also has to call `search('')`.
- `DebouncedQueryBuilder.withToken` also stops outdated requests, instead of only ignoring their answers:

```dart
DebouncedQueryBuilder<List<User>>.withToken(
  onQuery: (query, token) {
    token.onCancel(() => debugPrint('Stop the request for $query'));
    return searchUsers(query);
  },
  onResult: (users) => setState(() => _users = users),
  onClear: () => setState(() => _users = []),
  builder: (context, search, isLoading) => TextField(onChanged: search),
)
```

### ConcurrentAsyncThrottledBuilder

```dart
ConcurrentAsyncThrottledBuilder(
  mode: ConcurrencyMode.enqueue,
  onPressed: () => uploadFile(),
  onSuccess: () => showSuccess(), // not called for dropped calls
  onError: (error, stackTrace) => showError(error),
  builder: (context, upload, isLoading, pendingCount) => ElevatedButton(
    onPressed: upload,
    child: Text(isLoading ? 'Uploading ($pendingCount)' : 'Upload'),
  ),
)
```

### Stream Listeners

```dart
// Auto-cancel on dispose
StreamSafeListener<int>(
  stream: counterStream,
  onData: (value) => updateCounter(value),
  child: CounterDisplay(),
);

// Debounce stream events
StreamDebounceListener<String>(
  stream: searchQueryStream,
  duration: Duration(milliseconds: 300),
  onData: (query) => performSearch(query),
  child: SearchResults(),
);

// Throttle stream events
StreamThrottleListener<Offset>(
  stream: mouseMoveStream,
  duration: Duration(milliseconds: 16),
  onData: (position) => updateCursor(position),
  child: CanvasView(),
);
```

### Text Controllers

```dart
// Debounced text controller
final controller = DebouncedTextController(
  duration: Duration(milliseconds: 300),
  onChanged: (text) => validate(text),
);

// Async search controller
final searchController = AsyncDebouncedTextController<List<User>>(
  duration: Duration(milliseconds: 300),
  onChanged: (query) => api.search(query),
  onSuccess: (users) => setState(() => _users = users),
  onError: (error, stackTrace) => showError(error),
  onLoadingChanged: (loading) => setState(() => _isLoading = loading),
);

// Pass textController to a TextField, and dispose both controllers.
TextField(controller: searchController.textController);
```

---

## Flutter Hooks

```dart
import 'package:flutter_debounce_throttle_hooks/flutter_debounce_throttle_hooks.dart';

class MyWidget extends HookWidget {
  const MyWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final searchText = useState('');
    final debouncedSearch = useDebouncedCallback<String>(
      (text) => search(text),
      duration: Duration(milliseconds: 300),
    );

    final throttledSubmit = useThrottledCallback(
      () => submit(),
      duration: Duration(milliseconds: 500),
    );

    final debouncedText = useDebouncedValue(
      searchText.value,
      duration: Duration(milliseconds: 300),
    );

    return Column(
      children: [
        TextField(onChanged: debouncedSearch),
        ElevatedButton(onPressed: throttledSubmit, child: Text('Submit')),
      ],
    );
  }
}
```

| Hook | Returns | Description |
|------|---------|-------------|
| `useDebouncer` | `Debouncer` | Debouncer instance |
| `useThrottler` | `Throttler` | Throttler instance |
| `useAsyncDebouncer` | `AsyncDebouncer` | Async debouncer |
| `useAsyncThrottler` | `AsyncThrottler` | Async throttler |
| `useDebouncedCallback<T>` | `void Function(T)` | Debounced callback |
| `useThrottledCallback` | `VoidCallback` | Throttled callback |
| `useDebouncedValue<T>` | `T` | Debounced value |
| `useThrottledValue<T>` | `T` | Throttled value |

---

## Extensions

### Duration Extensions

```dart
300.ms;       // Duration(milliseconds: 300)
2.seconds;    // Duration(seconds: 2)
5.minutes;    // Duration(minutes: 5)
1.hours;      // Duration(hours: 1)
```

### Callback Extensions

```dart
final search = () => api.search(query);
final debouncedSearch = search.debounced(300.ms);
final throttledSearch = search.throttled(500.ms);
```

---

## State Management Mixin

Works with Provider, GetX, Bloc, Riverpod, MobX, etc.

```dart
class MyController with ChangeNotifier, EventLimiterMixin {
  List<User> users = [];

  Future<void> onSearchChanged(String text) async {
    final found = await debounceAsync('search', () => api.search(text));
    // Not called if a newer search took over, or after dispose.
    found.whenSuccess((result) {
      users = result;
      notifyListeners();
    });
  }

  Future<void> onSubmitPressed() async {
    final result = await throttleAsync('submit', () => api.submit(users));
    result.whenDropped(() => showBusy()); // a submit is still running
  }

  @override
  void dispose() {
    disposeLimiters(); // Clean up, and ignore calls that still arrive
    super.dispose();
  }
}
```

### Available Methods

```dart no-check
mixin EventLimiterMixin {
  void debounce(String id, void Function() action, {Duration? duration});
  void throttle(String id, void Function() action, {Duration? duration});
  Future<DebounceResult<T>> debounceAsync<T>(String id, Future<T> Function() action,
      {Duration? duration});
  Future<ThrottlerResult> throttleAsync(String id, Future<void> Function() action,
      {Duration? maxDuration});
  void cancel(String id);
  void remove(String id);
  void cancelAll(); // usable again afterwards
  void disposeLimiters(); // for good
  bool isLimiterActive(String id);
  int get activeLimitersCount;
}
```

> **Important:** Mixin does NOT auto-dispose. Call `disposeLimiters()` in your controller's `dispose()` method.

Outside classes that you can mix into, use `EventLimiterGroup` from the core package. It has the same methods:

```dart
final limiters = EventLimiterGroup();
limiters.debounce('search', () => search(query), duration: 300.ms);
limiters.dispose();
```

---

## Global Configuration

### Memory management

For `EventLimiterMixin` with changing IDs, limiters that were not used for 10 minutes are removed once there are more than 100. A timer checks this every minute while the count is above the threshold.

```dart
void main() {
  DebounceThrottleConfig.init(
    limiterAutoCleanupTTL: Duration(minutes: 5),    // Faster cleanup
    limiterAutoCleanupThreshold: 50,                // Lower threshold
  );
  runApp(MyApp());
}
```

**To disable auto-cleanup** (not recommended):
```dart
DebounceThrottleConfig.init(
  limiterAutoCleanupTTL: null,  // ⚠️ Requires manual cleanup!
);
```

### Logging Configuration

```dart
void main() {
  DebounceThrottleConfig.init(
    enableDebugLog: kDebugMode,
    logLevel: LogLevel.warning,
    logHandler: (level, message, name, timestamp) {
      print('[$level] $message');
    },
  );
  runApp(MyApp());
}
```

### Debug Logging

```dart
final debouncer = Debouncer(
  duration: Duration(milliseconds: 300),
  debugMode: true,
  name: 'SearchDebouncer',
);
```
