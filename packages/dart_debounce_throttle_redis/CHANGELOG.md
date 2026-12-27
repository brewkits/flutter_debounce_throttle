## 1.0.1

- New README. No code changes.

## 1.0.0

- First release. `RedisRateLimiterStore` moves here from `dart_debounce_throttle` 2.x and is now atomic: a Lua script reads, refills and takes tokens in one step, using the clock of Redis.
