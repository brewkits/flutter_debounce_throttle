<div align="center">

# flutter_debounce_throttle

**Stop double submits and outdated search results in Flutter.**

*Debounce, throttle, async locking and rate limiting where async calls report what happened · Widgets, Hooks, Riverpod · Pure Dart core for servers*

[![pub.dev](https://img.shields.io/pub/v/flutter_debounce_throttle?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/flutter_debounce_throttle)
[![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/flutter_debounce_throttle/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-MIT-2563EB?style=flat-square)](https://opensource.org/licenses/MIT)

[Two Bugs](#two-bugs-two-widgets) &nbsp;·&nbsp; [Packages](#packages) &nbsp;·&nbsp; [The Honest API](#the-honest-api--zero-silent-failures) &nbsp;·&nbsp; [Quick Start](#quick-start) &nbsp;·&nbsp; [Comparison](#why-this-library) &nbsp;·&nbsp; [Documentation](#documentation)

</div>

---

| Debounced Search | Anti-Spam Button | Async Submit |
|:---:|:---:|:---:|
| ![Search](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_search_debounce.gif) | ![Throttle](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_throttle_antispam.gif) | ![Submit](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_async_submit.gif) |
| **Concurrency Replace** | **Hooks Edition** | **Riverpod Integration** |
| ![Replace](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_concurrency_replace.gif) | ![Hooks](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_hooks_debounce.gif) | ![Riverpod](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_debounce.gif) |

---

## Two bugs, two widgets

**The user taps "Pay" twice, and pays twice.** A fixed throttle does not help when the request takes longer than the throttle. `AsyncThrottledCallbackBuilder` stays locked until the request ends.

**The answer for "da" arrives after the answer for "dart", and replaces it.** A debounce alone does not help, because both requests were sent. `DebouncedQueryBuilder` ignores the outdated answer.

Both show the loading state for you and clean up with the widget. See [Quick Start](#quick-start).

---

## The Honest API — Zero Silent Failures

If a limiter only returns `void`, the caller cannot know that an action was dropped. Here async throttlers return a `ThrottlerResult` and async debouncers a `DebounceResult`, and `when` asks for both branches:

```dart
final throttler = ConcurrentAsyncThrottler();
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
| **Dart servers, CLI & shared core** | [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) | Pure Dart (zero Flutter dependency) — Token Bucket `RateLimiter`, `BatchThrottler`, 4-mode `ConcurrentAsyncThrottler`, `EventLimiterGroup` |
| **Dart servers with Redis** | [`dart_debounce_throttle_redis`](https://pub.dev/packages/dart_debounce_throttle_redis) | One rate limit for all servers, enforced atomically in Redis |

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
TextField(onChanged: (query) => debouncer(() => search(query)));
```

### 3. Controller / ViewModel mixin (Provider, Bloc, GetX, ChangeNotifier)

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

### 4. Server & CLI Token Bucket / Batching (`dart_debounce_throttle`)

```dart
// Outbound API budget control (Token Bucket)
final limiter = RateLimiter(maxTokens: 10, refillRate: 2);
if (limiter.tryAcquire()) await callUpstreamApi();

// Coalesce high-frequency writes into batches
final entries = <LogEntry>[];
final batcher = BatchThrottler(
  duration: 1.seconds,
  maxWait: 5.seconds, // also flush while events keep coming
  onBatchExecute: (actions) {
    for (final action in actions) {
      action(); // fills `entries`
    }
    db.insertBatch(List.of(entries));
    entries.clear();
  },
);
batcher(() => entries.add(logEntry));
```

---

## Which One Do I Need?

| Situation | Use |
| :--- | :--- |
| Search box that calls an API | `DebouncedQueryBuilder` |
| Button that starts a request (submit, pay) | `AsyncThrottledCallbackBuilder` |
| Button that only opens a page | `ThrottledInkWell` |
| Auto-save: skip the states in between, the last one wins | `ConcurrentAsyncThrottler` with `keepLatest` |
| Send messages one by one, in order | `ConcurrentAsyncThrottler` with `enqueue` |
| Only the newest request counts (tabs, filters) | `ConcurrentAsyncThrottler` with `replace` |
| Scroll or pointer events | `HighFrequencyThrottler` |
| Many small writes, one batch | `BatchThrottler` |
| At most N calls per second, bursts allowed | `RateLimiter` |

Widgets, hooks and the Riverpod controller clean up on their own. Limiters that you create yourself need `dispose()`; the mixin needs `disposeLimiters()`.

---

## Why This Library

| Capability | `flutter_debounce_throttle` | `easy_debounce` | Manual `Timer` |
| :--- | :---: | :---: | :---: |
| **Tells whether an async call ran** | ✅ | ❌ (`EasyThrottle` returns a `bool` for sync calls) | ❌ |
| **Cleans up with the widget** | ✅ (widgets, hooks, Riverpod) | ❌ (global map) | ❌ (manual) |
| **Async lock, outdated results ignored** | ✅ | ❌ | ❌ |
| **Concurrency modes (`drop`, `replace`, `enqueue`, `keepLatest`)** | ✅ | ❌ | ❌ |
| **Ready-to-use Flutter widgets, Hooks & Riverpod** | ✅ | ❌ | ❌ |
| **Token Bucket & Distributed (Redis) rate limiting** | ✅ | ❌ | ❌ |
| **Runtime dependencies** | `meta` only | 0 | 0 |

---

## Quality

| Check | How |
| :--- | :--- |
| **Every change** | Formatting, static analysis, all tests and at least 95% line coverage per package, in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) |
| **Supported versions** | CI also runs against the oldest supported Flutter and against Riverpod 2.6 and 3 |
| **Clean-up** | Widget tests fail on leftover timers, stream subscriptions and leaked objects |
| **Documentation** | The Dart samples in the guides are compiled in CI |

---

## Documentation

| Guide | Contents |
| :--- | :--- |
| [API Reference](docs/API_REFERENCE.md) | Complete controller, widget, stream extension, and rate-limiter signatures |
| [Best Practices](docs/BEST_PRACTICES.md) | Concurrency mode selection, lifecycle hygiene, and distributed Redis setup |
| [Migration Guide](MIGRATION_GUIDE.md) | Upgrade from 2.x, or switch from `rxdart` and manual `Timer` |
| [Coming from `easy_debounce`](docs/FROM_EASY_DEBOUNCE.md) | Every call of `easy_debounce` and its counterpart here |
| [FAQ](FAQ.md) | Common architectural questions and troubleshooting |
| [Interactive Examples](example/) | Runnable Flutter demo app (also builds for the web) |

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Library Page](https://brewkits.dev/libraries/flutter-debounce-throttle) &nbsp;·&nbsp; [pub.dev (`flutter`)](https://pub.dev/packages/flutter_debounce_throttle) &nbsp;·&nbsp; [pub.dev (`dart`)](https://pub.dev/packages/dart_debounce_throttle) &nbsp;·&nbsp; [Issues](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
