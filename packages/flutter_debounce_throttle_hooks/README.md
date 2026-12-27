<div align="center">

[![flutter_debounce_throttle_hooks: Debounce and throttle as Flutter hooks.](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/banner_flutter_debounce_throttle_hooks.png)](https://pub.dev/packages/flutter_debounce_throttle_hooks)

**Debounce and throttle as Flutter hooks.**<br>
Every limiter is disposed with its widget: no `initState`, no `dispose()`.

[![pub version](https://img.shields.io/pub/v/flutter_debounce_throttle_hooks?style=flat-square&color=02569B&label=pub)](https://pub.dev/packages/flutter_debounce_throttle_hooks) [![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle_hooks?style=flat-square&color=0D9488&label=points)](https://pub.dev/packages/flutter_debounce_throttle_hooks/score) [![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-2563EB?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle/blob/main/LICENSE)

</div>

## Install

```sh
flutter pub add flutter_debounce_throttle_hooks
```

## Search without outdated results

![Typing "hooks" calls the API once](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_hooks_debounce.gif)

```dart
class SearchBox extends HookWidget {
  const SearchBox({super.key});

  @override
  Widget build(BuildContext context) {
    final users = useState(<User>[]);
    final debouncer = useAsyncDebouncer(duration: 300.ms);

    Future<void> onChanged(String text) async {
      final result = await debouncer(() => api.search(text));
      // Not called if a newer search took over, or after dispose.
      result.whenSuccess((found) => users.value = found);
    }

    return Column(
      children: [
        TextField(onChanged: onChanged),
        Text('${users.value.length} users'),
      ],
    );
  }
}
```

## Submit once

`useAsyncThrottler` stays locked until the request ends, however long it takes:

```dart
class PayButton extends HookWidget {
  const PayButton({super.key});

  @override
  Widget build(BuildContext context) {
    final throttler = useAsyncThrottler();
    return FilledButton(
      onPressed: () => throttler(() => processPayment()),
      child: const Text('Pay'),
    );
  }
}
```

## All hooks

| Hook | Use it to |
| :--- | :--- |
| `useDebouncedCallback`, `useThrottledCallback` | Wrap one callback |
| `useDebouncedValue`, `useThrottledValue` | Get a value that changes less often |
| `useAsyncDebouncer` | Search: only the last request counts |
| `useAsyncThrottler` | Submit: locked until the request ends |
| `useDebouncer`, `useThrottler` | Control a limiter yourself |

## Packages

| For | Package | What you get |
| :--- | :--- | :--- |
| Flutter apps | [`flutter_debounce_throttle`](https://pub.dev/packages/flutter_debounce_throttle) | Widgets, the mixin and the whole core |
| `flutter_hooks` | **`flutter_debounce_throttle_hooks`** (this one) | `useDebouncer`, `useAsyncThrottler`, `useDebouncedValue` and more |
| Riverpod 2.6 and 3 | [`flutter_debounce_throttle_riverpod`](https://pub.dev/packages/flutter_debounce_throttle_riverpod) | `ref.eventLimiter()`, disposed with the provider |
| Servers, CLI, shared code | [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) | Pure Dart: rate limiting, batching, async concurrency |
| Servers with Redis | [`dart_debounce_throttle_redis`](https://pub.dev/packages/dart_debounce_throttle_redis) | One rate limit for all servers, enforced atomically |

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

Made by **[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [Report an issue](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
