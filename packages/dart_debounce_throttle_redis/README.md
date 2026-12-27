<div align="center">

[![dart_debounce_throttle_redis: one rate limit for all your Dart servers, enforced in Redis](https://raw.githubusercontent.com/brewkits/flutter_debounce_throttle/main/docs/images/banner_dart_debounce_throttle_redis.png)](https://pub.dev/packages/dart_debounce_throttle_redis)

**One rate limit for all your Dart servers, enforced in Redis.**<br>
The Redis store for `DistributedRateLimiter` of [`dart_debounce_throttle`](https://pub.dev/packages/dart_debounce_throttle).

[![pub version](https://img.shields.io/pub/v/dart_debounce_throttle_redis?style=flat-square&color=02569B&label=pub)](https://pub.dev/packages/dart_debounce_throttle_redis) [![pub points](https://img.shields.io/pub/points/dart_debounce_throttle_redis?style=flat-square&color=0D9488&label=points)](https://pub.dev/packages/dart_debounce_throttle_redis/score) [![CI](https://img.shields.io/github/actions/workflow/status/brewkits/flutter_debounce_throttle/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/brewkits/flutter_debounce_throttle/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-2563EB?style=flat-square)](https://github.com/brewkits/flutter_debounce_throttle/blob/main/LICENSE)

</div>

## Install

```sh
dart pub add dart_debounce_throttle dart_debounce_throttle_redis redis
```

## Limit each user

```dart no-check
import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:dart_debounce_throttle_redis/dart_debounce_throttle_redis.dart';
import 'package:redis/redis.dart';

// Once, when the server starts.
final redis = await RedisConnection().connect('localhost', 6379);
final store = RedisRateLimiterStore(redis: redis);

// For each request.
final limiter = DistributedRateLimiter(
  key: 'user:$userId',
  store: store,
  maxTokens: 100, // burst
  refillRate: 10, // per refillInterval
  refillInterval: const Duration(seconds: 1),
);

if (!await limiter.tryAcquire()) {
  final wait = await limiter.timeUntilNextToken;
  return Response(429, headers: {'Retry-After': '${wait.inSeconds + 1}'});
}
```

> [!IMPORTANT]
> Choose a key that the client cannot make up, such as the authenticated user ID. `X-Forwarded-For` is sent by the client: only use it if your own proxy sets it.

## What you can rely on

- **The limit holds across servers.** Reading, refilling and taking happen in one Lua script, and Redis runs scripts one at a time. CI checks this against a real Redis with many connections racing for one bucket.
- **Clocks do not matter.** The script uses the time of Redis.
- **Keys clean up after themselves.** A key expires when its bucket would be full again.

## When Redis is down

You decide, per limiter:

```dart no-check
DistributedRateLimiter(
  key: 'login:$userId',
  store: store,
  maxTokens: 5,
  refillInterval: const Duration(minutes: 1),
  onStoreFailure: StoreFailurePolicy.deny, // default: allow
  storeTimeout: const Duration(milliseconds: 200), // default: 1 second
  onError: (error, stackTrace) => reportError(error),
);
```

`allow` keeps your service running without a limit. `deny` keeps the limit, but rejects every call until Redis is back. The `redis` client does not reconnect by itself: create a new connection and store after a failure.

## Requirements

Redis 5 or newer. In a cluster each limiter uses a single key, so no hash tags are needed.

## Coming from `dart_debounce_throttle` 2.x

`RedisRateLimiterStore` used to be a file inside the core package. It has the same name here and reads the same keys. See the [migration guide](https://github.com/brewkits/flutter_debounce_throttle/blob/main/MIGRATION_GUIDE.md).

---

<div align="center">

**Did it save you a bug?** A [⭐ on GitHub](https://github.com/brewkits/flutter_debounce_throttle) or a 👍 on pub.dev helps others find it.

Made by **[BrewKits](https://brewkits.dev)** &nbsp;·&nbsp; [GitHub](https://github.com/brewkits/flutter_debounce_throttle) &nbsp;·&nbsp; [Report an issue](https://github.com/brewkits/flutter_debounce_throttle/issues)

</div>
