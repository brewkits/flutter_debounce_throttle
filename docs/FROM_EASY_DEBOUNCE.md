# Coming from `easy_debounce`

`easy_debounce` is small and does its job. If you debounce a few synchronous callbacks, there is no reason to switch. Consider it if you have one of these problems:

- A slow answer to an old search replaces the newer one.
- A button sends its request twice because the request takes longer than the throttle.
- Tags are global: two screens that use the same tag cancel each other, and a forgotten `cancel` fires after the page is gone.

## The smallest change

`EventLimiterGroup` also works with IDs. Make one per class instead of one for the whole app:

```dart
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';

final limiters = EventLimiterGroup();

void onSearchChanged(String text) {
  limiters.debounce('search', () => search(text), duration: 300.ms);
}
```

| `easy_debounce` 2.0 | Here |
| :--- | :--- |
| `EasyDebounce.debounce(tag, duration, action)` | `limiters.debounce(id, action, duration: duration)` |
| `EasyThrottle.throttle(tag, duration, action)` | `limiters.throttle(id, action, duration: duration)` |
| The `bool` returned by `EasyThrottle.throttle` | Ask before the call: `limiters.isActive(id)` |
| `onAfter` of `EasyThrottle.throttle` | No counterpart |
| `EasyDebounce.cancel(tag)` | `limiters.cancel(id)` |
| `EasyDebounce.cancelAll()` | `limiters.cancelAll()`, or `dispose()` when you are done |
| `EasyDebounce.fire(tag)` | `flush` of a `Debouncer` of your own |
| `EasyDebounce.count()` | `limiters.activeCount` |

Without a `duration` the default applies: 300 ms for debounce, 500 ms for throttle.

In a controller, `with EventLimiterMixin` gives you the same methods directly. Call `disposeLimiters()` in its `dispose()`.

## Search: ignore outdated answers

```dart no-check
// Before: the answer that arrives last wins, not the newest one
EasyDebounce.debounce('search', const Duration(milliseconds: 300), () async {
  final users = await api.search(text);
  if (mounted) setState(() => _users = users);
});
```

```dart
// After: with loading state, and nothing to cancel in dispose()
DebouncedQueryBuilder<List<User>>(
  duration: 300.ms,
  onQuery: (text) => api.search(text),
  onResult: (users) => setState(() => _users = users),
  onError: (error, stackTrace) => showError(error),
  builder: (context, search, isLoading) => TextField(onChanged: search),
)
```

## Submit: lock until the request ends

```dart no-check
// Before: a request slower than 2 seconds can be sent twice
EasyThrottle.throttle('pay', const Duration(seconds: 2), () => processPayment());
```

```dart
// After
AsyncThrottledCallbackBuilder(
  onPressed: () => processPayment(),
  onError: (error, stackTrace) => showError(error),
  builder: (context, pay, isLoading) => ElevatedButton(
    onPressed: isLoading ? null : pay,
    child: Text(isLoading ? 'Paying...' : 'Pay'),
  ),
)
```
