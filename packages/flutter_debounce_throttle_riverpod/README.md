<div align="center">

# flutter_debounce_throttle_riverpod

**Lifecycle-safe Riverpod `Ref`-bound debounce, throttle & concurrency controllers for `flutter_debounce_throttle`**

[![pub.dev](https://img.shields.io/pub/v/flutter_debounce_throttle_riverpod?style=flat-square&color=02569B&label=pub.dev)](https://pub.dev/packages/flutter_debounce_throttle_riverpod)
[![pub points](https://img.shields.io/pub/points/flutter_debounce_throttle_riverpod?style=flat-square&color=0D9488&label=pub%20points)](https://pub.dev/packages/flutter_debounce_throttle_riverpod/score)
[![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-MIT-2563EB?style=flat-square)](https://opensource.org/licenses/MIT)

</div>

---

Riverpod integration for [flutter_debounce_throttle](https://pub.dev/packages/flutter_debounce_throttle).  
`EventLimiterController` ties debounce/throttle timers to a Riverpod `Ref` lifecycle — zero boilerplate, auto-cleanup on provider dispose.

| Debounced Search Notifier | Provider Auto-Dispose |
|:---:|:---:|
| ![Riverpod Search](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_debounce.gif) | ![Auto-Dispose](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/demo_riverpod_autodispose.gif) |

---

## Why this package?

Most debounce/throttle solutions either cause memory leaks (manual `Timer`) or require 20+ lines of boilerplate in your `Notifier`. This package reduces it to **1 line** while ensuring perfect memory safety.

---

## Installation

```yaml
dependencies:
  flutter_debounce_throttle_riverpod: ^1.0.2
```

---

## Quick start

### Notifier (recommended)

```dart
@riverpod
class SearchNotifier extends _$SearchNotifier {
  // Not `late final`: build() runs again on every rebuild.
  late EventLimiterController _limiter;

  @override
  SearchState build() {
    // ✅ 1 line: auto-disposes with provider
    _limiter = ref.eventLimiter(); 
    return SearchState.initial();
  }

  void onSearch(String query) {
    _limiter.debounce('search', () async {
      state = SearchState.loading();
      state = SearchState.data(await api.search(query));
    });
  }
}
```

---

## Quality Assurance

| Guarantee | How |
|-----------|-----|
| **570+ tests** | Battle-tested core (verified in all UI packages) |
| **Lifecycle-safe** | Tied to `Ref.onDispose()` — zero manual cleanup |
| **Async Support** | Handles Futures, cancellation, and race conditions |

---

## Which Package?

| You are building... | Package |
|---------------------|---------|
| Flutter app + **Riverpod** | **`flutter_debounce_throttle_riverpod`** ← you are here |
| Flutter app + hooks | [`flutter_debounce_throttle_hooks`](https://pub.dev/packages/flutter_debounce_throttle_hooks) |
| Flutter app (most users) | [`flutter_debounce_throttle`](https://pub.dev/packages/flutter_debounce_throttle) |

---

<p align="center">
  <a href="https://github.com/brewkits/flutter_debounce_throttle">GitHub</a> ·
  <a href="https://github.com/brewkits/flutter_debounce_throttle/blob/main/FAQ.md">FAQ</a> ·
  <a href="https://github.com/brewkits/flutter_debounce_throttle/blob/main/docs/API_REFERENCE.md">API Reference</a>
</p>

---

<div align="center">

**[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [Monorepo (`flutter_debounce_throttle`)](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [pub.dev](https://pub.dev/packages/flutter_debounce_throttle_riverpod) &nbsp;·&nbsp; [Issues](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
