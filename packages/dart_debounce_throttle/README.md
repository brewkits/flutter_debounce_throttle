<div align="center">

# dart_debounce_throttle

**Debounce, throttle, Token Bucket rate limiting, batching & async concurrency control for pure Dart**

*Servers (Serverpod, Dart Frog), CLI tools & shared domain layers · Redis store as a separate package · Explicit `Executed` / `Dropped` results · Zero Flutter dependency*

[![pub.dev](https://img.shields.io/pub/v/dart_debounce_throttle?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/dart_debounce_throttle)
[![pub points](https://img.shields.io/pub/points/dart_debounce_throttle?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/dart_debounce_throttle/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![Pure Dart](https://img.shields.io/badge/Platform-Pure_Dart-0284C7?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-2563EB?style=flat-square)](https://opensource.org/licenses/MIT)

</div>

---

## Installation

```yaml
dependencies:
  dart_debounce_throttle: ^3.0.0
```

---

## The Honest API — No Silent Failures

`ThrottlerResult` and `DebounceResult` tell the caller whether the work ran; `when` asks for both branches:

```dart
final throttler = ConcurrentAsyncThrottler();
final result = await throttler.call(() async => await processPayment(order));

result.when(
  onExecuted: () => sendConfirmationEmail(order),
  onDropped:  () => log.warn('Request dropped — worker busy'),
);
```

---

## Quick Start

```dart
// 1. Outbound API rate limiting (Token Bucket)
final limiter = RateLimiter(maxTokens: 10, refillRate: 2);
if (limiter.tryAcquire()) await callExpensiveApi();

// 2. Coalesce database writes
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

// 3. Leading-edge debounce (cache stampede protection)
final debouncer =
    Debouncer(duration: 5.seconds, leading: true, trailing: false);
debouncer(() => refreshCache());
```

---

## Core Toolkit

| Class | Use Case |
| :--- | :--- |
| `RateLimiter` | Token Bucket algorithm for burst-tolerant API rate control |
| `DistributedRateLimiter` | Rate limit shared by several servers, in Redis ([`dart_debounce_throttle_redis`](https://pub.dev/packages/dart_debounce_throttle_redis)) or your own store |
| `BatchThrottler` | Aggregates high-frequency events into bounded batch executions |
| `ConcurrentAsyncThrottler` | 4 concurrency strategies (`drop`, `replace`, `enqueue`, `keepLatest`) |
| `AsyncDebouncer` | Debounces async work and ignores the results of superseded calls |
| `AsyncThrottler` | Locks async execution with configurable timeout guards |
| `EventLimiterGroup` | All of these by ID: `group.debounce('search', ...)` |
| `Debouncer` / `Throttler` | Synchronous leading/trailing-edge traffic control |
| `HighFrequencyThrottler` | Timestamp-gated throttling without `Timer` allocation overhead |
| **Stream Extensions** | Idiomatic `.debounce()` and `.throttle()` operators on any `Stream<T>` |

---

## Quality Guarantees

| Check | How |
| :--- | :--- |
| **Every change** | Formatting, static analysis, all tests and at least 95% line coverage per package, in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) |
| **Supported versions** | CI also runs against the oldest supported Flutter |
| **Documentation** | The Dart samples in the guides are compiled in CI |
| **Small footprint** | Pure Dart, depends only on `meta` |

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Library Page](https://brewkits.dev/libraries/dart-debounce-throttle) &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [API Reference](https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/API_REFERENCE.md) &nbsp;·&nbsp; [FAQ](https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md)

</div>
