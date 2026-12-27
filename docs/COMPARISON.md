# Comparison with alternatives

What each option does, so you can pick the smallest one that fits. Package versions, pub points and release dates change; check them on [pub.dev](https://pub.dev) before you decide.

| You need | Good choice |
| :--- | :--- |
| One debounced callback in one screen | A `Timer` or `easy_debounce` |
| Loading state, stale-response handling, ready-made widgets | `flutter_debounce_throttle` |
| Combining and transforming many streams | `rxdart` |
| Debounce, throttle or rate limiting in pure Dart (server, CLI) | `dart_debounce_throttle` |

## Features

| Feature | flutter_debounce_throttle | easy_debounce | rxdart | `Timer` |
| :--- | :---: | :---: | :---: | :---: |
| Debounce and throttle | ✅ | ✅ | ✅ | By hand |
| Ignores the result of an outdated request | ✅ | ❌ | ✅ `switchMap` | By hand |
| Tells the caller whether an async call ran | ✅ | ❌ | ❌ | By hand |
| `drop` / `enqueue` / `replace` / `keepLatest` for async work | ✅ | ❌ | With operators | ❌ |
| Flutter widgets with loading state | ✅ | ❌ | ❌ | ❌ |
| Cleans up with the widget | ✅ widgets, hooks, Riverpod | ❌ by ID | ❌ by subscription | By hand |
| Token bucket rate limiter, batching | ✅ | ❌ | `buffer` operators | ❌ |
| General stream operators | ❌ | ❌ | ✅ | ❌ |

Limiters that you create yourself (`Debouncer()`, `EventLimiterMixin`) still need `dispose()` or `cancelAll()`. Only the widgets, the hooks and the Riverpod controller clean up on their own.

## A debounced search, side by side

### With a `Timer`

```dart no-check
Timer? _timer;
int _requestId = 0;
bool _isLoading = false;

void _onChanged(String query) {
  _timer?.cancel();
  _timer = Timer(const Duration(milliseconds: 300), () async {
    final id = ++_requestId;
    setState(() => _isLoading = true);
    try {
      final users = await api.search(query);
      if (!mounted || id != _requestId) return;
      setState(() => _users = users);
    } finally {
      if (mounted && id == _requestId) setState(() => _isLoading = false);
    }
  });
}

@override
void dispose() {
  _timer?.cancel();
  super.dispose();
}
```

### With `rxdart`

```dart no-check
final _query = PublishSubject<String>();

late final _users = _query
    .debounceTime(const Duration(milliseconds: 300))
    .switchMap((query) => Stream.fromFuture(api.search(query)));

@override
void dispose() {
  _query.close();
  super.dispose();
}
```

### With this package

```dart
DebouncedQueryBuilder<List<User>>(
  duration: 300.ms,
  onQuery: (query) => api.search(query),
  onResult: (users) => setState(() => _users = users),
  onError: (error, stackTrace) => showError(error),
  builder: (context, search, isLoading) => Column(
    children: [
      TextField(onChanged: search),
      if (isLoading) const LinearProgressIndicator(),
    ],
  ),
)
```

## When not to use this package

- Your app already uses `rxdart` everywhere: `debounceTime` and `switchMap` do the job.
- You debounce a single callback: a `Timer` is ten lines and has no dependency.
- You need a strict limit across several servers: use one atomic command in the database, for example the [Lua script example](../example/server_demo/redis_rate_limiter/). `DistributedRateLimiter` reads and writes in two steps, so servers that act at the same moment can let extra requests through.

See the [migration guide](../MIGRATION_GUIDE.md) for step-by-step changes.
