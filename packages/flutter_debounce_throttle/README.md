<div align="center">

[![flutter_debounce_throttle: Stop double submits and outdated search results in Flutter.](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/banner_flutter_debounce_throttle.png)](https://pub.dev/packages/flutter_debounce_throttle)

**Stop double submits and outdated search results in Flutter.**<br>
Debounce, throttle, async locks and rate limiting: as widgets, hooks, Riverpod controllers and pure Dart.

[![pub version](https://img.shields.io/pub/v/flutter_debounce_throttle?style=flat-square&color=02569B&label=pub)](https://pub.dev/packages/flutter_debounce_throttle) [![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle?style=flat-square&color=0D9488&label=points)](https://pub.dev/packages/flutter_debounce_throttle/score) [![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-2563EB?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle/blob/main/LICENSE)

</div>

[![Left, a timer: three payments sent and the results for "da" under the query "dart". Right, this package: one payment and the right results.](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_before_after.gif)](https://brewkits.dev/flutter_debounce_throttle/)

<div align="center">

**[▶ Try it in your browser](https://brewkits.dev/flutter_debounce_throttle/)**

</div>

## Why you will like it

- 💳 **No double submits.** The button stays locked until the request ends, not just for 500 ms.
- 🔎 **No outdated results.** An old answer never replaces a newer one.
- 🧹 **Nothing to clean up.** Widgets, hooks and Riverpod controllers dispose themselves.
- 📣 **Nothing fails in silence.** Async calls tell you whether they ran, and errors reach your handler.
- 🪶 **Small.** The core is pure Dart and depends only on `meta`.

## Install

```sh
flutter pub add flutter_debounce_throttle
```

## Two bugs, two widgets

### 💳 The user taps "Pay" twice, and pays twice

A fixed throttle does not help when the request takes longer than the throttle. This button stays locked until the request ends:

```dart
AsyncThrottledCallbackBuilder(
  onPressed: () => processPayment(),
  onError: (error, stackTrace) => showError(error),
  builder: (context, pay, isLoading) => FilledButton(
    onPressed: isLoading ? null : pay,
    child: Text(isLoading ? 'Paying...' : 'Pay'),
  ),
)
```

> [!IMPORTANT]
> A lock in the app is not enough for payments. Also send an idempotency key, so that the server can reject duplicates.

### 🔎 The answer for "da" arrives after the answer for "dart"

A debounce alone does not help, because both requests were sent. This search ignores the outdated answer:

```dart
DebouncedQueryBuilder<List<User>>(
  duration: 300.ms,
  onQuery: (text) => api.search(text),
  onResult: (users) => setState(() => _users = users),
  onError: (error, stackTrace) => showError(error),
  builder: (context, search, isLoading) => TextField(
    onChanged: search,
    decoration: InputDecoration(
      suffixIcon: isLoading ? const CircularProgressIndicator() : null,
    ),
  ),
)
```

Both show the loading state and clean up with the widget. No `Timer`, no `dispose()`.

## What you no longer write

A safe search by hand needs a timer, a request counter, a loading flag and `dispose()`:

```dart no-check
Timer? _timer;
int _requestId = 0;
bool _isLoading = false;

void _onChanged(String query) {
  _timer?.cancel();
  _timer = Timer(const Duration(milliseconds: 300), () async {
    final id = ++_requestId;
    setState(() => _isLoading = true);
    try {
      final users = await api.search(query);
      if (!mounted || id != _requestId) return;
      setState(() => _users = users);
    } finally {
      if (mounted && id == _requestId) setState(() => _isLoading = false);
    }
  });
}

@override
void dispose() {
  _timer?.cancel();
  super.dispose();
}
```

`DebouncedQueryBuilder` above does all of it.

## Which one do I need?

| You have | Use |
| :--- | :--- |
| 💳 A button that starts a request (submit, pay) | `AsyncThrottledCallbackBuilder` |
| 🔎 A search box that calls an API | `DebouncedQueryBuilder` |
| ⌨️ A field that filters a list or validates input | `DebouncedTextField` |
| 👆 A button that only opens a page | `ThrottledInkWell` |
| ✋ Drag, pan or pinch gestures | `ThrottledGestureDetector` |
| 💾 Auto-save, where the last state wins | `ConcurrentAsyncThrottler`, mode `keepLatest` |
| 💬 Messages to send one by one, in order | `ConcurrentAsyncThrottler`, mode `enqueue` |
| 🗂️ Tabs or filters, where only the newest request counts | `ConcurrentAsyncThrottler`, mode `replace`, with `callWithToken` |
| 📜 Scroll or pointer events | `HighFrequencyThrottler` |
| 📦 Many small writes to send as one batch | `BatchThrottler` |
| 🚦 At most N calls per second, bursts allowed | `RateLimiter` |

Widgets, hooks and the Riverpod controller clean up on their own. Limiters that you create yourself need `dispose()`, and the mixin needs `disposeLimiters()`.

## See it work

| Lock until the request ends | One API call for seven keystrokes | Outdated requests ignored |
|:---:|:---:|:---:|
| ![Five taps on a submit button send the form once](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_async_submit.gif) | ![Typing "flutter" calls the API once](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_search_debounce.gif) | ![Only the last of four requests shows its result](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_concurrency_replace.gif) |

## More than widgets

**In a controller or view model** (Provider, Bloc, GetX, `ChangeNotifier`):

```dart
class SearchController with ChangeNotifier, EventLimiterMixin {
  List<User> results = [];

  Future<void> onSearch(String text) async {
    final found = await debounceAsync('search', () => api.search(text));
    // Not called if a newer search took over, or after dispose.
    found.whenSuccess((users) {
      results = users;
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

**When you must know whether it ran:**

```dart
final throttler = ConcurrentAsyncThrottler();
final result = await throttler(() => submitOrder(orderId));

result.when(
  onExecuted: () => showSuccessDialog(),
  onDropped: () => showError('Already in progress'),
);
```

**One line for a button that only opens a page:**

```dart
ThrottledInkWell(onTap: () => openDetails(), child: const Text('Details'))
```

## Packages

| For | Package | What you get |
| :--- | :--- | :--- |
| Flutter apps | **`flutter_debounce_throttle`** (this one) | Widgets, the mixin and the whole core |
| `flutter_hooks` | [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) | `useDebouncer`, `useAsyncThrottler`, `useDebouncedValue` and more |
| Riverpod 2.6 and 3 | [`flutter_debounce_throttle_riverpod`](https://pub.dev/packages/flutter_debounce_throttle_riverpod) | `ref.eventLimiter()`, disposed with the provider |
| Servers, CLI, shared code | [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) | Pure Dart: rate limiting, batching, async concurrency |
| Servers with Redis | [`dart_debounce_throttle_redis`](https://pub.dev/packages/dart_debounce_throttle_redis) | One rate limit for all servers, enforced atomically |

## How it compares

| | This package | `easy_debounce` | A `Timer` |
| :--- | :---: | :---: | :---: |
| Locks until an async call ends | ✅ | ❌ | By hand |
| Ignores outdated results | ✅ | ❌ | By hand |
| Loading state included | ✅ | ❌ | By hand |
| Cleans up with the widget | ✅ widgets, hooks, Riverpod | ❌ by ID | By hand |
| Tells whether an async call ran | ✅ | ❌ | By hand |
| Rate limiting and batching | ✅ | ❌ | ❌ |

One debounced callback on one screen? A `Timer` is enough. See the [full comparison](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/COMPARISON.md), with code side by side.

## Tested

- More than 700 tests. Every change runs them all, the analyzer, and a coverage check of at least 95% per package in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml).
- CI also covers the oldest supported Flutter, and Riverpod 2.6 and 3.
- Widget tests fail on leftover timers and leaked objects.
- The Dart samples on this page are compiled in CI.

## Documentation

| Guide | What is in it |
| :--- | :--- |
| 📖 [API reference](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/API_REFERENCE.md) | Every class, widget and option |
| 🧭 [Best practices](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/BEST_PRACTICES.md) | Choosing a mode, cleaning up, limits across servers |
| 🔁 [Migration guide](https://github.com/brewkits/flutter_debounce_throttle/blob/main/MIGRATION_GUIDE.md) | From 2.x, `rxdart` or a `Timer` |
| 🚚 [Coming from `easy_debounce`](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/FROM_EASY_DEBOUNCE.md) | Every call and its counterpart here |
| ❓ [FAQ](https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md) | Short answers to common questions |
| 🎮 [Example app](https://github.com/brewkits/flutter_debounce_throttle/tree/main/example) | All features, on mobile and web |

---

<div align="center">

**Did it save you a bug?** A [⭐ on GitHub](https://github.com/brewkits/flutter_debounce_throttle) or a 👍 on pub.dev helps others find it.

Made by **[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Library page](https://brewkits.dev/libraries/flutter-debounce-throttle) &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [Report an issue](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
