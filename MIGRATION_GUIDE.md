# Migration Guide

How to upgrade from 2.x, and how to switch from other libraries.

- [From 2.x to 3.0](#from-2x-to-30)
- [From `easy_debounce`](#from-easy_debounce)
- [From a manual `Timer`](#from-manual-timer)
- [From `rxdart`](#from-rxdart)
- [From a custom throttle](#from-custom-throttle-implementation)

---

## From 2.x to 3.0

Upgrade to 2.4.7 first: it fixes bugs without breaking the API. Then:

### 1. Look for `== null` after an async debounce

This is the one change the compiler may not stop you at. A cancelled call used to return `null`; now it returns a result object. **A check such as `if (result == null)` still compiles, but is never true.** The analyzer reports it as `unnecessary_null_comparison`, so run `dart analyze` and fix every such warning.

```dart no-check
// 2.x
final users = await debounceAsync('search', () => api.search(text));
if (users == null) return;
show(users);

// 3.0
final result = await debounceAsync('search', () => api.search(text));
result.whenSuccess(show);
```

This applies to `AsyncDebouncer.call()`, `EventLimiterMixin.debounceAsync()`, `EventLimiterController.debounceAsync()` (Riverpod) and `useAsyncDebouncer`. `callWithResult()` and `debounceAsyncResult()` do the same as before and are deprecated.

### 2. Decide what happens to errors

Errors without a handler used to disappear. Now they are uncaught errors, which Flutter reports through `PlatformDispatcher.onError`. You may see errors in your crash reports that were always there.

To handle them yourself, pass `onError` to `Debouncer`, `DebouncedQueryBuilder`, `AsyncThrottledCallbackBuilder`, `ConcurrentAsyncThrottledBuilder`, `AsyncDebouncedTextController` or the stream listener.

**On a server this matters more:** an uncaught error ends a plain Dart program. Pass `onError` to each `Debouncer`, or start the server inside `runZonedGuarded`.

### 3. In the mixin, call `disposeLimiters()`

`cancelAll()` still works, but a call that arrives later starts a new timer on the disposed object. `disposeLimiters()` ignores such calls.

### 4. Rate limits in Redis

```yaml
dependencies:
  dart_debounce_throttle: ^3.0.0
  dart_debounce_throttle_redis: ^1.0.0
```

| 2.x | 3.0 |
| :--- | :--- |
| `import '.../rate_limiter_stores/redis_store.dart'` | `import 'package:dart_debounce_throttle_redis/dart_debounce_throttle_redis.dart'` |
| `RedisRateLimiterStore(ttl: ...)` | Not needed: keys expire when the bucket would be full |
| `RedisRateLimiterStore(onError: ...)` | `DistributedRateLimiter(onError: ...)` |
| Throwing from `onError` to reject calls | `onStoreFailure: StoreFailurePolicy.deny` |
| `DistributedRateLimiter.dispose()` | `reset()`, but only if you want to fill the bucket for all servers |
| `isHealthy()`, `getKeyCount()`, `clearAll()` | Send the command through your Redis connection |
| `MemcachedRateLimiterStore` | Removed. Implement `AsyncRateLimiterStore` with check-and-set |

Existing keys are read as they are. While servers with 2.x and 3.0 run side by side, the limit is as loose as in 2.x.

**Your own store** needs one atomic `tryAcquire` instead of `fetchState` and `saveState`. `RateLimitRequest.apply` does the calculation; the API docs of `AsyncRateLimiterStore` show an example with a database lock. Errors of your store used to reach the caller of `tryAcquire()`. Now the limiter allows the call, unless you choose `deny`.

### 5. Renamed and removed

| 2.x | 3.0 |
| :--- | :--- |
| `AsyncDebouncer.run()`, `BatchThrottler.add()` | `call()` |
| `cancelLimiter(id)`, `cancelAllLimiters()` | `cancel(id)`, `cancelAll()` |
| `AsyncDebouncedCallbackBuilder` | `DebouncedQueryBuilder` |
| `DistributedRateLimiter(useEpochTime: ...)` | Delete the argument |
| `ThrottledCallback`, `DebouncedCallback` | `ThrottledBuilder`, `DebouncedBuilder` (the old ones work until 4.0) |
| `AsyncThrottledCallback` | `AsyncThrottledBuilder` (works until 4.0) |
| `AsyncDebouncedCallback` | `DebouncedQueryBuilder` (works until 4.0) |
| `ThrottledTapWidget`, `DebouncedTapWidget` | `ThrottledGestureDetector`, `DebouncedBuilder` (work until 4.0) |

---

## From `easy_debounce`

See [Coming from `easy_debounce`](docs/FROM_EASY_DEBOUNCE.md).

---

## From Manual `Timer`

### Before (Manual Timer)

```dart no-check
class SearchWidget extends StatefulWidget {
  @override
  _SearchWidgetState createState() => _SearchWidgetState();
}

class _SearchWidgetState extends State<SearchWidget> {
  Timer? _debounceTimer;

  void _onSearchChanged(String query) {
    // Cancel previous timer
    _debounceTimer?.cancel();

    // Start new timer
    _debounceTimer = Timer(Duration(milliseconds: 500), () {
      // BUG: no mounted check!
      setState(() {
        // search logic
      });
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel(); // Easy to forget!
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(onChanged: _onSearchChanged);
  }
}
```

### After (flutter_debounce_throttle)

#### Option 1: Widget-based (Simplest)

```dart
class SearchWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DebouncedBuilder(
      duration: Duration(milliseconds: 500),
      builder: (context, debounce) => TextField(
        onChanged: (query) => debounce(() {
          // Not called after the widget is removed
          // search logic
        })?.call(),
      ),
    );
  }
}
// No dispose needed — handled automatically.
```

#### Option 2: Controller-based

```dart
class SearchController with ChangeNotifier, EventLimiterMixin {
  void onSearch(String query) {
    debounce('search', () {
      // search logic
    }, duration: Duration(milliseconds: 500));
  }

  @override
  void dispose() {
    disposeLimiters(); // One line cleans up everything
    super.dispose();
  }
}
```

### Problems Solved

| Manual Timer Problem | flutter_debounce_throttle |
|----------------------|---------------------------|
| Forgetting cancel | ✅ Automatic in widgets |
| Missing mounted check | ✅ Built into the widgets |
| Boilerplate code | ✅ One-liner |
| Hard to test | ✅ Easy to test with Mixin |
| No loading state | ✅ Built-in isLoading |

---

## From `rxdart`

### Before (rxdart)

```dart no-check
import 'package:rxdart/rxdart.dart';

class SearchBloc {
  final _searchController = BehaviorSubject<String>();
  late final Stream<List<User>> results;

  SearchBloc() {
    results = _searchController
        .debounceTime(Duration(milliseconds: 500))
        .distinct()
        .switchMap((query) => _searchApi(query))
        .handleError((error) {
          // error handling
        });
  }

  void search(String query) => _searchController.add(query);

  Stream<List<User>> _searchApi(String query) async* {
    yield await api.search(query);
  }

  void dispose() {
    _searchController.close();
  }
}
```

### After (flutter_debounce_throttle)

```dart
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';

class SearchBloc with ChangeNotifier, EventLimiterMixin {
  List<User> results = [];
  bool isLoading = false;

  Future<void> search(String query) async {
    isLoading = true;
    notifyListeners(); // or emit()

    final result = await debounceAsync(
      'search',
      () => api.search(query),
      duration: Duration(milliseconds: 500),
    );

    // Not called if a newer search took over: that one is still loading.
    result.whenSuccess((users) {
      results = users;
      isLoading = false;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    disposeLimiters();
    super.dispose();
  }
}
```

### When to Use Each

- **Use rxdart when:** You need full reactive programming — `combineLatest`, `merge`, `zip`, complex stream transformations.
- **Use flutter_debounce_throttle when:** You need debounce/throttle for UI events, lifecycle-safe async, or rate limiting without reactive overhead.
- **Use both:** rxdart for the data layer, flutter_debounce_throttle for the UI layer.

---

## From Custom Throttle Implementation

### Before (Custom)

```dart no-check
class ThrottledButton extends StatefulWidget {
  final VoidCallback onPressed;
  final Duration throttleDuration;

  const ThrottledButton({
    required this.onPressed,
    this.throttleDuration = const Duration(milliseconds: 500),
  });

  @override
  _ThrottledButtonState createState() => _ThrottledButtonState();
}

class _ThrottledButtonState extends State<ThrottledButton> {
  bool _isThrottling = false;
  Timer? _timer;

  void _handlePress() {
    if (_isThrottling) return;

    setState(() => _isThrottling = true);
    widget.onPressed();

    _timer = Timer(widget.throttleDuration, () {
      if (mounted) {
        setState(() => _isThrottling = false);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: _isThrottling ? null : _handlePress,
      child: Text('Submit'),
    );
  }
}
```

### After (flutter_debounce_throttle)

```dart
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';

// Option 1: ThrottledInkWell (drop-in, 1 line)
ThrottledInkWell(
  duration: Duration(milliseconds: 500),
  onTap: () => print('Throttled tap!'),
  child: Container(
    padding: EdgeInsets.all(16),
    child: Text('Submit'),
  ),
)
```

```dart
// Option 2: ThrottledBuilder (more flexible)
ThrottledBuilder(
  duration: Duration(milliseconds: 500),
  builder: (context, throttle) => ElevatedButton(
    onPressed: throttle(() => print('Throttled!')),
    child: Text('Submit'),
  ),
)
```

---

## Migration Checklist

### Step 1: Install

```yaml
dependencies:
  flutter_debounce_throttle: ^3.0.0
```

### Step 2: Update imports

```dart no-check
// Remove
// import 'package:easy_debounce/easy_debounce.dart';

// Add
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
```

### Step 3: Update code

**In a Controller / ViewModel:**
```dart
class MyController extends ChangeNotifier
    with EventLimiterMixin { // Add mixin

  void onAction() {
    debounce('action-id', () {
      // logic
    });
  }

  @override
  void dispose() {
    disposeLimiters(); // Add this line
    super.dispose();
  }
}
```

**In a Widget:**
```dart no-check
// Replace Timer logic with DebouncedBuilder or ThrottledBuilder
```

### Step 4: Verify

- Run the app — no crashes
- Leave a page while a call is pending — no errors
- Test hot reload

---

## Troubleshooting

### "setState() called after dispose()"

**Cause:** Callback fires after widget has been disposed.

```dart no-check
// Bad
debouncer.call(() {
  setState(() {}); // May crash
});

// Good
debouncer.call(() {
  if (mounted) {
    setState(() {});
  }
});

// Best: use a widget such as DebouncedBuilder, which checks this for you
```

### Callbacks still fire after the controller is gone

**Cause:** `EventLimiterMixin` does not know when your class is disposed.

```dart no-check
@override
void dispose() {
  disposeLimiters(); // Required!
  super.dispose();
}
```

---

## Resources

- [API Reference](https://pub.dev/documentation/flutter_debounce_throttle/latest/)
- [Examples](https://github.com/brewkits/flutter_debounce_throttle/tree/main/example)
- [GitHub Issues](https://github.com/brewkits/flutter_debounce_throttle/issues)
- [FAQ](https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md)

If you run into issues during migration, open a [New Issue](https://github.com/brewkits/flutter_debounce_throttle/issues/new) with the `migration` label.
