<div align="center">

[![dart_debounce_throttle: Rate limiting, batching and async concurrency for pure Dart.](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/banner_dart_debounce_throttle.png)](https://pub.dev/packages/dart_debounce_throttle)

**Rate limiting, batching and async concurrency for pure Dart.**<br>
For servers, command-line tools and shared code. No Flutter needed.

[![pub version](https://img.shields.io/pub/v/dart_debounce_throttle?style=flat-square&color=02569B&label=pub)](https://pub.dev/packages/dart_debounce_throttle) [![pub points](https://img.shields.io/pub/points/dart_debounce_throttle?style=flat-square&color=0D9488&label=points)](https://pub.dev/packages/dart_debounce_throttle/score) [![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-2563EB?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle/blob/main/LICENSE)

</div>

## Install

```sh
dart pub add dart_debounce_throttle
```

## What it solves

**🚦 Stay below the limit of an API**

```dart
final limiter = RateLimiter(maxTokens: 10, refillRate: 2); // 2 per second
if (limiter.tryAcquire()) await callExpensiveApi();
```

**📦 Write a thousand log lines in one go**

```dart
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

**🔒 Run one job at a time, and know if a call was dropped**

```dart
final throttler = ConcurrentAsyncThrottler();
final result = await throttler(() => processPayment(order));

result.when(
  onExecuted: () => sendConfirmationEmail(order),
  onDropped: () => log.warn('Already running'),
);
```

## All classes

| Class | Use it to |
| :--- | :--- |
| `RateLimiter` | Allow N calls per interval, with bursts (token bucket) |
| `DistributedRateLimiter` | Share a limit between servers, in [Redis](https://pub.dev/packages/dart_debounce_throttle_redis) or your own store |
| `EventLimiterGroup` | Use all of these by ID: `group.debounce('search', ...)` |
| `BatchThrottler` | Collect many events into one batch |
| `ConcurrentAsyncThrottler` | Choose what happens to calls while one is running: `drop`, `enqueue`, `replace` or `keepLatest` |
| `AsyncDebouncer` | Wait for a pause, and ignore outdated results |
| `AsyncThrottler` | Lock until an async call ends |
| `Debouncer`, `Throttler` | Limit synchronous calls, on the leading or trailing edge |
| `HighFrequencyThrottler` | Limit very frequent events without a `Timer` |
| `Stream.debounce()`, `Stream.throttle()` | The same for streams |

## Packages

| For | Package | What you get |
| :--- | :--- | :--- |
| Flutter apps | [`flutter_debounce_throttle`](https://pub.dev/packages/flutter_debounce_throttle) | Widgets, the mixin and the whole core |
| `flutter_hooks` | [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) | `useDebouncer`, `useAsyncThrottler`, `useDebouncedValue` and more |
| Riverpod 2.6 and 3 | [`flutter_debounce_throttle_riverpod`](https://pub.dev/packages/flutter_debounce_throttle_riverpod) | `ref.eventLimiter()`, disposed with the provider |
| Servers, CLI, shared code | **`dart_debounce_throttle`** (this one) | Pure Dart: rate limiting, batching, async concurrency |
| Servers with Redis | [`dart_debounce_throttle_redis`](https://pub.dev/packages/dart_debounce_throttle_redis) | One rate limit for all servers, enforced atomically |

## Tested

- More than 700 tests. Every change runs them all, the analyzer, and a coverage check of at least 95% per package in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml).
- CI also covers the oldest supported Flutter.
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

Made by **[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Library page](https://brewkits.dev/libraries/dart-debounce-throttle) &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [Report an issue](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
