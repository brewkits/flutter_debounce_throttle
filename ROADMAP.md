# Roadmap

What exists, and what might come next. Released changes are listed in the [changelog](CHANGELOG.md).

## Released

| Version | Main change |
| :--- | :--- |
| 3.0 | Every async call reports its result, and errors are never silent. Rate limits in Redis are atomic, in the new package `dart_debounce_throttle_redis`. |
| 2.4 | `DistributedRateLimiter`, `ThrottledGestureDetector`, and a package for Riverpod. |
| 2.3 | Limiters that are no longer used are removed by default. |
| 2.2 | `onError` on all limiters. |
| 2.0 | The core became its own pure Dart package, `dart_debounce_throttle`. |

## Under consideration

Ideas without a date or a promise. A 👍 or a use case in an issue helps to choose.

- A text field with the debounce built in.
- Pausing all limiters, for example while the device is offline.
- Ready-made rate limiting middleware for Shelf, Dart Frog or Serverpod.
- Benchmarks that anyone can run.

## Suggest something

[Open an issue](https://github.com/brewkits/flutter_debounce_throttle/issues) and describe the problem you want to solve. To work on it yourself, see [CONTRIBUTING.md](CONTRIBUTING.md).
