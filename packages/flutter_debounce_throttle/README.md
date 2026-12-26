<div align="center">

# flutter_debounce_throttle

**Stop double submits and outdated search results in Flutter.**

*Explicit `Executed` / `Dropped` results · Ready-to-use anti-spam widgets · 4 concurrency modes · Zero external dependencies*

[![pub.dev](https://img.shields.io/pub/v/flutter_debounce_throttle?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/flutter_debounce_throttle)
[![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/flutter_debounce_throttle/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-MIT-2563EB?style=flat-square)](https://opensource.org/licenses/MIT)

</div>

---

| Debounced Search | Anti-Spam Button | Async Submit |
|:---:|:---:|:---:|
| ![Search](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_search_debounce.gif) | ![Throttle](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_throttle_antispam.gif) | ![Submit](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_async_submit.gif) |
| **Concurrency Replace** | **Hooks Edition** | **Riverpod Integration** |
| ![Replace](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_concurrency_replace.gif) | ![Hooks](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_hooks_debounce.gif) | ![Riverpod](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_debounce.gif) |

---

## Installation

```yaml
dependencies:
  flutter_debounce_throttle: ^3.0.0
```

Companion packages in the same monorepo:
- [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) — `flutter_hooks` bindings
- [`flutter_debounce_throttle_riverpod`](https://pub.dev/packages/flutter_debounce_throttle_riverpod) — Riverpod `Ref`-bound controllers
- [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) — pure-Dart engine for servers, CLI & shared packages

---

## The Honest API — No Silent Failures

If a limiter only returns `void`, the caller cannot know that an action was dropped. Here async throttlers return a `ThrottlerResult` and async debouncers a `DebounceResult`, and `when` asks for both branches:

```dart
final throttler = ConcurrentAsyncThrottler();
final result = await throttler.call(() async => await submitOrder(orderId));

result.when(
  onExecuted: () => showSuccessDialog(),
  onDropped:  () => showError('Server busy — please try again.'),
);
```

---

## Quick Start

**Anti-spam button (1 line):**
```dart
ThrottledInkWell(onTap: () => openDetails(), child: const Text('Details'))
```

`ThrottledInkWell` blocks for a fixed time (500ms by default) and does not wait for async work. For payments and other requests, lock until the request finishes:

```dart
AsyncThrottledCallbackBuilder(
  onPressed: () => processPayment(),
  onError: (error, stackTrace) => showError(error),
  builder: (context, pay, isLoading) => ElevatedButton(
    onPressed: isLoading ? null : pay,
    child: isLoading ? const CircularProgressIndicator() : const Text('Pay'),
  ),
)
```

Client-side locking is not enough on its own for payments: also send an idempotency key so the server can reject duplicates.

**Debounced search:**
```dart
final debouncer = Debouncer(duration: 300.ms);
TextField(onChanged: (s) => debouncer(() => search(s)));
```

**Lock several async actions together:**
```dart
AsyncThrottledBuilder(
  builder: (context, throttle) => ElevatedButton(
    onPressed: throttle(() => submitForm()),
    child: const Text('Submit'),
  ),
)
```

**Controller / ViewModel mixin (Provider, Riverpod, GetX, Bloc):**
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

---

## Built-in Widgets

| Widget | Purpose |
| :--- | :--- |
| `AsyncThrottledCallbackBuilder` | Button that stays locked until its request ends, with loading and error handling |
| `ThrottledInkWell` | Material ripple button with built-in tap throttling |
| `ThrottledGestureDetector` | `GestureDetector` with throttled taps and drag updates; skipped movement is added to the next update |
| `AsyncThrottledBuilder` | Ignores further calls while a `Future` is running (no loading flag) |
| `ConcurrentAsyncThrottledBuilder` | Full 4-mode async concurrency control (`drop`, `replace`, `enqueue`, `keepLatest`) |
| `DebouncedQueryBuilder` | Search input builder with debouncing and loading state; outdated results are ignored |
| `StreamDebounceListener`, `StreamThrottleListener` | Listen to a stream while the widget is shown |

---

## Quality Assurance

| Check | How |
| :--- | :--- |
| **Every change** | Formatting, static analysis, all tests and at least 95% line coverage per package, in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) |
| **Supported versions** | CI also runs against the oldest supported Flutter and against Riverpod 2.6 and 3 |
| **Clean-up** | Widget tests fail on leftover timers, stream subscriptions and leaked objects |
| **Documentation** | The Dart samples in the guides are compiled in CI |

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [API Reference](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/API_REFERENCE.md) &nbsp;·&nbsp; [Best Practices](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/BEST_PRACTICES.md) &nbsp;·&nbsp; [FAQ](https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md)

</div>
