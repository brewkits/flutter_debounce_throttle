## 2.0.1

- New README. No code changes.

## 2.0.0

See the [migration guide](https://github.com/brewkits/flutter_debounce_throttle/blob/main/MIGRATION_GUIDE.md#from-2x-to-30).

### Breaking
- `debounceAsync` returns a `DebounceResult` instead of `T?`, and `throttleAsync` a `ThrottlerResult`. **`if (result == null)` still compiles, but is never true.**

### Changed
- Limiters with changing IDs are cleaned up automatically, as in `EventLimiterMixin`.
- `isActive` is also true while the action of an async debounce is running.

### Deprecated
- `debounceAsyncResult`: use `debounceAsync`, which returns the same.

## 1.0.3

### Fixed
- A new `duration` for an existing ID is applied.

### Documentation
- Examples declare the limiter `late` instead of `late final`, which threw `LateInitializationError` when the provider was rebuilt.
- New README and demos: the example app no longer shows outdated search results or protects payments with a fixed throttle.

## 1.0.2

- **Metadata**: Add missing CHANGELOG entries to fix pub.dev score validation.

## 1.0.1

- **Dependencies**: Broaden `riverpod` dependency to `">=2.6.0 <4.0.0"` to support Riverpod 3.x.
- **Dependencies**: Bump `lints` to `^6.0.0`.

## 1.0.0

### Initial release

- `EventLimiterController` — debounce/throttle controller that auto-disposes with a Riverpod `Ref` lifecycle.
- `Ref.eventLimiter()` extension for zero-boilerplate setup inside `build()`.
- `EventLimiterController.standalone()` constructor for use in `ConsumerStatefulWidget` without a ref.
- Supports debounce, throttle, async debounce (with `DebounceResult`), and async throttle keyed by string ID.
- Pure Dart — no Flutter dependency; works with any Riverpod notifier type.
