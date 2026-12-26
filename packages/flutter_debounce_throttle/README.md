<div align="center">

# flutter_debounce_throttle

**Lifecycle-safe debounce, throttle, Token Bucket rate limiting & async concurrency control for Flutter**

*Explicit `Executed` / `Dropped` results · Ready-to-use anti-spam widgets · 4 concurrency modes · Zero external dependencies*

[![pub.dev](https://img.shields.io/pub/v/flutter_debounce_throttle?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/flutter_debounce_throttle)
[![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/flutter_debounce_throttle/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![Tests](https://img.shields.io/badge/Tests-570%2B_Passed-059669?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle)
[![Coverage](https://img.shields.io/badge/Coverage-98%25-059669?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle)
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
  flutter_debounce_throttle: ^2.4.6
```

Companion packages in the same monorepo:
- [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) — `flutter_hooks` bindings
- [`flutter_debounce_throttle_riverpod`](https://pub.dev/packages/flutter_debounce_throttle_riverpod) — Riverpod `Ref`-bound controllers
- [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) — pure-Dart engine for servers, CLI & shared packages

---

## The Honest API — No Silent Failures

Most utilities return `void`, hiding whether an operation actually ran or was throttled away. `ThrottlerResult` and `DebounceResult` enforce explicit outcome handling at compile time:

```dart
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
TextField(onChanged: (s) => debouncer(() => search(s)))
```

**Async button with automatic loading lock:**
```dart
AsyncThrottledBuilder(
  builder: (context, throttle, isLoading) => ElevatedButton(
    onPressed: throttle(() async => await submitForm()),
    child: Text(isLoading ? 'Submitting...' : 'Submit'),
  ),
)
```

**Controller / ViewModel mixin (Provider, Riverpod, GetX, Bloc):**
```dart
class SearchController with ChangeNotifier, EventLimiterMixin {
  void onSearch(String text) {
    debounce('search', () async {
      _results = await api.search(text);
      notifyListeners();
    });
  }

  @override
  void dispose() {
    cancelAll();
    super.dispose();
  }
}
```

---

## Built-in Widgets

| Widget | Purpose |
| :--- | :--- |
| `ThrottledInkWell` | Material ripple button with built-in tap throttling |
| `ThrottledGestureDetector` | Drop-in `GestureDetector` replacement preventing double-taps |
| `AsyncThrottledBuilder` | Locks interactions and exposes `isLoading` while a `Future` is in flight |
| `ConcurrentAsyncThrottledBuilder` | Full 4-mode async concurrency control (`drop`, `replace`, `enqueue`, `keepLatest`) |
| `DebouncedQueryBuilder` | Search input builder with debouncing, cancellation, and loading state |
| `StreamDebounceListener` | Lifecycle-aware stream listener with built-in debounce/throttle |

---

## Quality Assurance

| Guarantee | Verification |
| :--- | :--- |
| **570+ tests** | Unit, widget, integration, security, performance & concurrency stress suites |
| **98% coverage** | All edge cases and disposal paths verified in CI |
| **Memory-safe** | Zero leaks verified via `leak_tracker_flutter_testing` |
| **Architecture-neutral** | `EventLimiterMixin` composes cleanly with any state management solution |

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [API Reference](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/API_REFERENCE.md) &nbsp;·&nbsp; [Best Practices](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/BEST_PRACTICES.md) &nbsp;·&nbsp; [FAQ](https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md)

</div>
