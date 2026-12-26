<div align="center">

# flutter_debounce_throttle_hooks

**Auto-disposing `flutter_hooks` bindings (`useDebouncer`, `useThrottler`, `useDebouncedCallback`) for `flutter_debounce_throttle`**

[![pub.dev](https://img.shields.io/pub/v/flutter_debounce_throttle_hooks?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/flutter_debounce_throttle_hooks)
[![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle_hooks?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/flutter_debounce_throttle_hooks/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-MIT-2563EB?style=flat-square)](https://opensource.org/licenses/MIT)

</div>

---

## The Traffic Control System — Hooks Edition

> No dispose. No initState. No boilerplate. Just hooks.

![Hooks Demo](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_hooks_debounce.gif)

[flutter_debounce_throttle](https://pub.dev/packages/flutter_debounce_throttle) for `flutter_hooks`: every limiter is disposed with the widget.

```dart
class SearchWidget extends HookWidget {
  const SearchWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final debouncedSearch = useDebouncedCallback<String>(
      (text) => api.search(text),
      duration: 300.ms,
    );

    return TextField(onChanged: debouncedSearch);
  }
}
```

---

## Why Hooks?

| Capability | StatefulWidget | Hooks Edition |
|------------|:---:|:---:|
| Memory Safe (Auto-dispose) | ✅ (Manual) | ✅ **Automatic** |
| Async Support | ✅ | ✅ |
| Boilerplate Lines | 15+ | **1** |
| Logic Reuse | ❌ Difficult | ✅ **High** |

---

## 5-Second Start

**Debounced Search:**
```dart
final debouncedSearch = useDebouncedCallback<String>(
  (text) => api.search(text),
  duration: 300.ms,
);
TextField(onChanged: debouncedSearch);
```

**Throttled Button:**
```dart
final throttledSubmit = useThrottledCallback(
  () => submitForm(),
  duration: 500.ms,
);
ElevatedButton(onPressed: throttledSubmit, child: Text('Submit'));
```

---

## Quality Assurance

| Check | How |
| :--- | :--- |
| **Every change** | Formatting, static analysis, all tests and at least 95% line coverage per package, in [CI](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) |
| **Supported versions** | CI also runs against the oldest supported Flutter and against Riverpod 2.6 and 3 |
| **Clean-up** | Widget tests fail on leftover timers, stream subscriptions and leaked objects |
| **Documentation** | The Dart samples in the guides are compiled in CI |

---

## Which Package?

| You are building... | Package |
|---------------------|---------|
| Flutter app + **hooks** | **`flutter_debounce_throttle_hooks`** ← you are here |
| Flutter app (no hooks) | [`flutter_debounce_throttle`](https://pub.dev/packages/flutter_debounce_throttle) |
| Dart server / CLI / Serverpod | [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle) |

---

<p align="center">
  <a href="https://github.com/brewkits/flutter_debounce_throttle">GitHub</a> ·
  <a href="https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md">FAQ</a> ·
  <a href="https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/API_REFERENCE.md">API Reference</a>
</p>

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Monorepo (`flutter_debounce_throttle`)](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [pub.dev](https://pub.dev/packages/flutter_debounce_throttle_hooks) &nbsp;·&nbsp; [Issues](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
