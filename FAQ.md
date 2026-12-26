# Frequently asked questions

- [Which class should I use?](#which-class-should-i-use)
- [Can a running Future be cancelled?](#can-a-running-future-be-cancelled)
- [Does this prevent "setState() called after dispose()"?](#does-this-prevent-setstate-called-after-dispose)
- [What do I have to dispose?](#what-do-i-have-to-dispose)
- [What does maxDuration do?](#what-does-maxduration-do)
- [How do I protect a payment button?](#how-do-i-protect-a-payment-button)
- [Why does call() return null?](#why-does-call-return-null)
- [Why not use a semaphore?](#why-not-use-a-semaphore)
- [How do I test code that uses this package?](#how-do-i-test-code-that-uses-this-package)

---

## Which class should I use?

| Situation | Use |
| :--- | :--- |
| Search box that calls an API | `DebouncedQueryBuilder`, or `AsyncDebouncer` outside widgets |
| Button that starts a request (submit, pay) | `AsyncThrottledCallbackBuilder` |
| Button that only opens a page | `ThrottledInkWell` |
| Validate a field while typing | `Debouncer` |
| Auto-save: skip the states in between, the last one wins | `ConcurrentAsyncThrottler` with `keepLatest` |
| Send messages one by one, in order | `ConcurrentAsyncThrottler` with `enqueue` |
| Switching tabs or filters: only the newest request counts | `ConcurrentAsyncThrottler` with `replace` |
| Scroll or pointer events | `HighFrequencyThrottler` |
| Many small writes, one batch | `BatchThrottler` |
| At most N calls per second, bursts allowed | `RateLimiter` |

## Can a running Future be cancelled?

No. Dart cannot stop a `Future` that has started. The package makes sure that an outdated **result** is not used: the old call completes as cancelled and only the newest one delivers a value.

```dart
final debouncer = AsyncDebouncer(duration: 300.ms);

final result = await debouncer.callWithResult(() => api.search(query));
if (result.isSuccess) showUsers(result.value);
```

The code inside the action still runs to its end. So keep side effects **after** the `await` on the limiter, as above, and not inside the action.

For long work that can stop early, use a token:

```dart
final throttler = ConcurrentAsyncThrottler(mode: ConcurrencyMode.replace);

throttler.callWithToken((token) async {
  for (final file in files) {
    if (token.isCancelled) return; // a newer call took over
    await upload(file);
  }
});
```

To really abort a network request, use your HTTP client's own cancellation as well.

## Does this prevent "setState() called after dispose()"?

The widgets check `mounted` before they update themselves and before `DebouncedQueryBuilder` calls `onResult`. Two kinds of callback still run after the widget is gone: `onError`, and `onSuccess` of `AsyncThrottledCallbackBuilder` and `ConcurrentAsyncThrottledBuilder`. You may want to log a result even then, so check `context.mounted` before you use the context in them.

A limiter that you use directly cannot know about your widget. `dispose()` stops calls that are still waiting, but an action that is already running continues, and a `setState` inside it would fail. Put the update after the `await`:

```dart
class _SearchPageState extends State<SearchPage> {
  final _debouncer = AsyncDebouncer(duration: const Duration(milliseconds: 300));
  List<User> _users = [];

  Future<void> _search(String query) async {
    final users = await _debouncer(() => api.search(query));
    if (users == null || !mounted) return; // outdated, or the page is gone
    setState(() => _users = users);
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(onChanged: _search);
}
```

## What do I have to dispose?

| You use | Clean-up |
| :--- | :--- |
| Widgets, hooks, `ref.eventLimiter()` | Automatic |
| `Debouncer`, `Throttler` and the other classes | Call `dispose()` |
| `EventLimiterMixin` | Call `cancelAll()` in your own `dispose()`, `close()` or `onClose()` |

With changing IDs in the mixin (`'like_$postId'`), limiters that were not used for 10 minutes are removed once there are more than 100. Change this with `DebounceThrottleConfig.init`, or call `remove(id)` yourself.

## What does maxDuration do?

It limits how long an async limiter stays locked if the action never finishes. The action itself is **not** stopped, so after the limit a second one can run next to the first.

- `AsyncThrottler` and `AsyncThrottledBuilder` unlock after 15 seconds by default.
- `AsyncThrottledCallbackBuilder` stays locked until the action ends, unless you set `maxDuration`.
- `ConcurrentAsyncThrottler`:
  - With an explicit `maxDuration`, `enqueue` and `keepLatest` start the waiting call when the limit is reached.
  - Without one, `enqueue` always waits for the running call. The other modes unlock after 15 seconds, so a call that arrives later can overlap.

If two runs must never overlap, put a timeout on the request itself, so that the action really ends.

## How do I protect a payment button?

```dart
AsyncThrottledCallbackBuilder(
  onPressed: () => processPayment(),
  onError: (error, stackTrace) => showError(error),
  builder: (context, pay, isLoading) => ElevatedButton(
    onPressed: isLoading ? null : pay,
    child: Text(isLoading ? 'Processing...' : 'Pay'),
  ),
)
```

Do not use `ThrottledInkWell` for this: it blocks for a fixed time and does not wait for the request. And always send an idempotency key to the server. The app can be restarted or the network can repeat a request, and no code in the app prevents that.

## Why does call() return null?

`AsyncDebouncer.call()` and `AsyncThrottler.call()` return `null` when the call was cancelled or dropped. If your action can also return `null`, use the variant that tells them apart:

```dart
final result = await asyncDebouncer.callWithResult(() => api.findUser(id));

result.when(
  onSuccess: (user) => showUser(user), // null: no such user
  onCancelled: () {},                  // a newer call took over
);
```

## Why not use a semaphore?

A semaphore limits **how many** tasks run at once. Debounce and throttle decide **when** a task runs and **which** calls are skipped. `ConcurrencyMode.enqueue` is the closest match to a semaphore with one permit.

## How do I test code that uses this package?

All delays use `Timer`, so virtual time works. In widget tests, `tester.pump(duration)` moves the clock. In plain Dart tests, use [`fake_async`](https://pub.dev/packages/fake_async):

```dart no-check
test('searches once after typing stops', () {
  fakeAsync((async) {
    var searches = 0;
    final debouncer = Debouncer(duration: const Duration(milliseconds: 300));

    debouncer(() => searches++);
    debouncer(() => searches++);
    async.elapse(const Duration(milliseconds: 300));

    expect(searches, 1);
  });
});
```

`RateLimiter` and `HighFrequencyThrottler` read the real clock and do not follow virtual time.

---

More: [API reference](docs/API_REFERENCE.md) · [Best practices](docs/BEST_PRACTICES.md) · [Migration guide](MIGRATION_GUIDE.md) · [Open an issue](https://github.com/brewkits/flutter_debounce_throttle/issues)
