<div align="center">

[![flutter_debounce_throttle_riverpod: Debounce and throttle in Riverpod notifiers.](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/banner_flutter_debounce_throttle_riverpod.png)](https://pub.dev/packages/flutter_debounce_throttle_riverpod)

**Debounce and throttle in Riverpod notifiers.**<br>
`ref.eventLimiter()` cancels its timers when the provider is disposed or rebuilt. Works with Riverpod 2.6 and 3.

[![pub version](https://img.shields.io/pub/v/flutter_debounce_throttle_riverpod?style=flat-square&color=02569B&label=pub)](https://pub.dev/packages/flutter_debounce_throttle_riverpod) [![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle_riverpod?style=flat-square&color=0D9488&label=points)](https://pub.dev/packages/flutter_debounce_throttle_riverpod/score) [![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-2563EB?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle/blob/main/LICENSE)

</div>

| One API call for eight keystrokes | Cancelled with the provider |
|:---:|:---:|
| ![Typing "riverpod" calls the API once](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_debounce.gif) | ![Resetting the provider cancels the waiting call](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_autodispose.gif) |

## Install

```sh
flutter pub add flutter_debounce_throttle_riverpod
```

## Use it in a notifier

```dart no-check
class SearchNotifier extends Notifier<SearchState> {
  // Not `late final`: build() runs again on every rebuild.
  late EventLimiterController _limiter;

  @override
  SearchState build() {
    _limiter = ref.eventLimiter(); // disposed with the provider
    return SearchState.initial();
  }

  Future<void> onSearch(String query) async {
    final result = await _limiter.debounceAsync(
      'search',
      () => api.search(query),
    );
    // Not called if a newer search took over, or the provider was disposed.
    result.whenSuccess((users) => state = SearchState.data(users));
  }

  // Locked until the request ends, however long it takes.
  Future<void> onSubmit() =>
      _limiter.throttleAsync('submit', () => api.submit());
}
```

It works the same with `@riverpod` classes and `AsyncNotifier`.

## What the controller can do

| Method | Use it to |
| :--- | :--- |
| `debounce`, `throttle` | Limit a synchronous action |
| `debounceAsync` | Search: only the last request counts, and you see which were cancelled |
| `throttleAsync` | Submit: locked until the request ends |
| `cancel(id)`, `cancelAll()` | Stop waiting calls |

Each ID has its own limiter, so one controller serves a whole notifier.

## Packages

| For | Package | What you get |
| :--- | :--- | :--- |
| Flutter apps | [`flutter_debounce_throttle`](https://pub.dev/packages/flutter_debounce_throttle) | Widgets, the mixin and the whole core |
| `flutter_hooks` | [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) | `useDebouncer`, `useAsyncThrottler`, `useDebouncedValue` and more |
| Riverpod 2.6 and 3 | **`flutter_debounce_throttle_riverpod`** (this one) | `ref.eventLimiter()`, disposed with the provider |
| Servers, CLI, shared code | [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) | Pure Dart: rate limiting, batching, async concurrency |
| Servers with Redis | [`dart_debounce_throttle_redis`](https://pub.dev/packages/dart_debounce_throttle_redis) | One rate limit for all servers, enforced atomically |

## Tested

- More than 700 tests. Every change runs them all, the analyzer, and a coverage check of at least 95% per package in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml).
- CI also covers the oldest supported Flutter, and Riverpod 2.6 and 3.
- Widget tests fail on leftover timers and leaked objects.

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

Made by **[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [Report an issue](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
