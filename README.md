<div align="center">

# flutter_debounce_throttle

**Lifecycle-safe debounce, throttle, Token Bucket rate limiting & async concurrency control for Flutter and Dart**

*Explicit `Executed` / `Dropped` result types (zero silent drops) · 4-mode race-condition control · Hooks, Riverpod & Redis server packages · Zero core dependencies*

[![pub.dev](https://img.shields.io/pub/v/flutter_debounce_throttle?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/flutter_debounce_throttle)
[![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/flutter_debounce_throttle/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![Tests](https://img.shields.io/badge/Tests-570%2B_Passed-059669?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![Coverage](https://img.shields.io/badge/Coverage-98%25-059669?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle)
[![License](https://img.shields.io/badge/License-MIT-2563EB?style=flat-square)](https://opensource.org/licenses/MIT)

[Packages](#packages) &nbsp;·&nbsp; [The Honest API](#the-honest-api--zero-silent-failures) &nbsp;·&nbsp; [Quick Start](#quick-start) &nbsp;·&nbsp; [Comparison](#why-this-library) &nbsp;·&nbsp; [Documentation](#documentation)

</div>

---

| Debounced Search | Anti-Spam Button | Async Submit |
|:---:|:---:|:---:|
| ![Search](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_search_debounce.gif) | ![Throttle](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_throttle_antispam.gif) | ![Submit](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_async_submit.gif) |
| **Concurrency Replace** | **Hooks Edition** | **Riverpod Integration** |
| ![Replace](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_concurrency_replace.gif) | ![Hooks](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_hooks_debounce.gif) | ![Riverpod](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_debounce.gif) |

---

## The Honest API — Zero Silent Failures

Most debounce and throttle utilities return `void`, silently swallowing dropped actions while callers assume the work succeeded. `ThrottlerResult` and `DebounceResult` make execution vs. drop outcomes explicit at compile time:

```dart
final result = await throttler.call(() async => await processPayment(order));

result.when(
  onExecuted: () => showSuccessDialog(),  // Payment actually executed
  onDropped:  () => showError('Request already in progress'),
);
```

---

## Packages

| Target Environment | Package | Scope |
| :--- | :--- | :--- |
| **Flutter apps** | [`flutter_debounce_throttle`](https://pub.dev/packages/flutter_debounce_throttle) | Drop-in widgets (`ThrottledInkWell`, `AsyncThrottledBuilder`, `DebouncedQueryBuilder`), `EventLimiterMixin`, and full core |
| **Flutter + `flutter_hooks`** | [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) | Auto-disposing `useDebouncer`, `useThrottler`, `useDebouncedValue` hooks |
| **Flutter + `riverpod`** | [`flutter_debounce_throttle_riverpod`](https://pub.dev/packages/flutter_debounce_throttle_riverpod) | `EventLimiterController` bound directly to Riverpod `Ref` lifecycle |
| **Dart servers, CLI & shared core** | [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) | Pure Dart (zero Flutter dependency) — Token Bucket `RateLimiter`, `BatchThrottler`, 4-mode `ConcurrentAsyncThrottler`, and Redis `DistributedRateLimiter` |

---

## Quick Start

### 1. Anti-spam button (1 line)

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

### 2. Debounced search

```dart
final debouncer = Debouncer(duration: 300.ms);
TextField(onChanged: (query) => debouncer(() => search(query)))
```

### 3. Controller / ViewModel mixin (Provider, Bloc, GetX, ChangeNotifier)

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

### 4. Server & CLI Token Bucket / Batching (`dart_debounce_throttle`)

```dart
// Outbound API budget control (Token Bucket)
final limiter = RateLimiter(maxTokens: 10, refillRate: 2);
if (limiter.tryAcquire()) await callUpstreamApi();

// Coalesce high-frequency writes into bounded batches
final batcher = BatchThrottler(
  duration: 1.seconds,
  maxBatchSize: 100,
  onBatchExecute: (entries) => db.insertBatch(entries),
);
batcher(() => logEntry);
```

---

## Why This Library

| Capability | `flutter_debounce_throttle` | `easy_debounce` | Manual `Timer` |
| :--- | :---: | :---: | :---: |
| **Explicit `Executed` / `Dropped` results** | ✅ | ❌ (`void`) | ❌ |
| **Lifecycle-safe auto-dispose** | ✅ | ❌ (global map) | ❌ (manual) |
| **Async / `Future` lock & cancellation** | ✅ | ❌ | ❌ |
| **Concurrency modes (`drop`, `replace`, `enqueue`, `keepLatest`)** | ✅ | ❌ | ❌ |
| **Ready-to-use Flutter widgets, Hooks & Riverpod** | ✅ | ❌ | ❌ |
| **Token Bucket & Distributed (Redis) rate limiting** | ✅ | ❌ | ❌ |
| **Runtime dependencies** | **0** (`meta` only) | 0 | 0 |

---

## Engineering & Quality Guarantees

| Metric | Verification |
| :--- | :--- |
| **570+ automated tests** | Unit, widget, concurrency-race, security, and high-frequency stress suites |
| **98% branch coverage** | Edge cases, cancellation paths, and error resets verified in CI |
| **Memory-leak verified** | Tested with `leak_tracker_flutter_testing` to ensure zero retained timers or closures |
| **DoS & memory bounds** | Bounded queues and automatic idle limiter cleanup for server workloads |

---

## Documentation

| Guide | Contents |
| :--- | :--- |
| [API Reference](docs/API_REFERENCE.md) | Complete controller, widget, stream extension, and rate-limiter signatures |
| [Best Practices](docs/BEST_PRACTICES.md) | Concurrency mode selection, lifecycle hygiene, and distributed Redis setup |
| [Migration Guide](MIGRATION_GUIDE.md) | Step-by-step migration from `easy_debounce`, `rxdart`, and manual `Timer` |
| [FAQ](FAQ.md) | Common architectural questions and troubleshooting |
| [Interactive Examples](example/) | Runnable Flutter UI and Redis server demos |

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Library Page](https://brewkits.dev/libraries/flutter-debounce-throttle) &nbsp;·&nbsp; [pub.dev (`flutter`)](https://pub.dev/packages/flutter_debounce_throttle) &nbsp;·&nbsp; [pub.dev (`dart`)](https://pub.dev/packages/dart_debounce_throttle) &nbsp;·&nbsp; [Issues](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
