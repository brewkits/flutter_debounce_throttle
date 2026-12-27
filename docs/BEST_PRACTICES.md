# Best Practices Guide

Practical patterns and recommendations for common use cases.

---

## Table of Contents

- [Button Anti-Spam](#button-anti-spam)
- [Payments and Timeouts](#payments-and-timeouts)
- [Search Input](#search-input)
- [Form Validation](#form-validation)
- [API Rate Limiting](#api-rate-limiting)
- [Scroll/Resize Events](#scrollresize-events)
- [Chat Messages](#chat-messages)
- [Auto-Save](#auto-save)
- [Analytics Batching](#analytics-batching)
- [Quick Reference](#quick-reference)
- [Common Mistakes](#common-mistakes)

---

## Button Anti-Spam

Prevent double clicks and duplicate submissions.

```dart
// Starts a request: locked until it ends, with a loading flag
AsyncThrottledCallbackBuilder(
  onPressed: () => submitOrder(),
  onError: (error, stackTrace) => showError(error),
  builder: (context, submit, isLoading) => ElevatedButton(
    onPressed: isLoading ? null : submit,
    child: Text(isLoading ? 'Sending...' : 'Submit'),
  ),
);

// Only navigates or toggles something: a fixed delay is enough
ThrottledInkWell(
  duration: 500.ms,
  onTap: () => openDetails(),
  child: Text('Details'),
);
```

---

## Payments and Timeouts

After a timeout you do not know if the payment went through. Ask the server while the button is still locked, instead of letting the user pay again blindly:

```dart
import 'dart:async';

AsyncThrottledCallbackBuilder(
  onPressed: () async {
    try {
      await api
          .pay(order, idempotencyKey: paymentKey)
          .timeout(const Duration(seconds: 20));
      showSuccess();
    } on TimeoutException {
      // Asks the server. The answer may still be "pending".
      await showPaymentStatus(paymentKey);
    }
  },
  onError: (error, stackTrace) => showError(error),
  builder: (context, pay, isLoading) => FilledButton(
    onPressed: isLoading ? null : pay,
    child: Text(isLoading ? 'Paying...' : 'Pay'),
  ),
);
```

- **Create the key once per payment, outside `onPressed`**, and reuse it for retries. With a new key for each tap, the server cannot detect duplicates.
- **Put the timeout on the request, not on the lock.** `maxDuration` unlocks the button while the payment may still be running.
- **Do not report success in `onSuccess` here.** It also runs after a timeout that you caught.
- A timeout stops the waiting, not the request. A lost connection is just as uncertain, so handle the network errors of your HTTP client in the same way.

---

## Search Input

Wait for user to stop typing before making API calls.

```dart
// In a widget: with loading state, outdated results are ignored
DebouncedQueryBuilder<List<User>>(
  duration: 300.ms,
  onQuery: (text) async => await api.search(text),
  onResult: (users) => setState(() => _users = users),
  onError: (error, stackTrace) => showError(error),
  builder: (context, search, isLoading) => TextField(
    onChanged: search,
    decoration: InputDecoration(
      suffixIcon: isLoading
        ? CircularProgressIndicator()
        : Icon(Icons.search),
    ),
  ),
);
```

---

## Form Validation

Validate input after user stops editing.

```dart
final validator = Debouncer(duration: 300.ms);

TextFormField(
  onChanged: (value) => validator.call(() => validateEmail(value)),
);

// Or check at once and again after the pause
final eagerValidator = Debouncer(
  duration: 300.ms,
  leading: true,   // Immediate feedback
  trailing: true,  // Final validation after pause
);
```

---

## API Rate Limiting

Allow bursts, but keep an average rate.

```dart
final limiter = RateLimiter(
  maxTokens: 100,        // Allow a burst of 100
  refillRate: 10,        // 10 requests/second sustained
  refillInterval: 1.seconds,
);

Future<void> sync() async {
  if (!limiter.tryAcquire()) {
    showRetry(limiter.timeUntilNextToken);
    return;
  }
  await api.sync();
}
```

On a server, keep one limiter per client. Choose a key that the client cannot make up, such as the authenticated user ID. The `X-Forwarded-For` header is sent by the client: only use it if your own proxy sets it, and then only the part your proxy added.

`DistributedRateLimiter` shares the limit between servers. For Redis, use [`dart_debounce_throttle_redis`](../packages/dart_debounce_throttle_redis/), which takes tokens in one atomic step. While the store does not work, requests are allowed by default; pass `onStoreFailure: StoreFailurePolicy.deny` where the limit protects something, such as a login, and use `onError` to be told.

---

## Scroll/Resize Events

```dart
final scrollThrottler = HighFrequencyThrottler(duration: 16.ms); // ~60 per second

NotificationListener<ScrollNotification>(
  onNotification: (notification) {
    scrollThrottler.call(() => updateParallax(notification.metrics.pixels));
    return false;
  },
  child: ListView(),
);
```

It compares timestamps and creates no timers. There is no trailing call, so handle `ScrollEndNotification` yourself if the final position matters.

---

## Chat Messages

Send messages in order, handle backpressure.

```dart
final chatSender = ConcurrentAsyncThrottler(
  mode: ConcurrencyMode.enqueue,  // Preserve order
  maxQueueSize: 20,               // Limit memory use
  queueOverflowStrategy: QueueOverflowStrategy.dropOldest,
);

void sendMessage(String text) {
  chatSender.call(() async => await api.sendMessage(text));
}
```

---

## Auto-Save

Save only the final version after rapid edits.

```dart
final autoSaver = ConcurrentAsyncThrottler(
  mode: ConcurrencyMode.keepLatest,
);

void onDocumentChanged(Document doc) {
  autoSaver.call(() async => await api.saveDraft(doc));
}

// While a save is running, only the latest edit waits; it is saved next.
```

Make the request itself time out in less than 15 seconds. After that (or after your own `maxDuration`) the limiter unlocks, and a new save could overlap with the old one.

---

## Analytics Batching

```dart
final events = <AnalyticsEvent>[];

final batcher = BatchThrottler(
  duration: 2.seconds,
  maxWait: 10.seconds, // also send while events keep coming
  onBatchExecute: (actions) {
    for (final action in actions) {
      action(); // fills `events`
    }
    analytics.trackBatch(List.of(events));
    events.clear();
  },
);

void trackEvent(String name) {
  batcher(() => events.add(AnalyticsEvent(name)));
}
```

Call `batcher.flush()` before the app goes to the background.

---

## Quick Reference

| Use case | Use | Options |
|----------|-----|---------|
| Button that starts a request | `AsyncThrottledCallbackBuilder` | - |
| Button that only navigates | `ThrottledInkWell` | - |
| Search input | `DebouncedQueryBuilder` | - |
| Form validation | `Debouncer` | - |
| API budget | `RateLimiter` | burst and rate |
| Scroll/resize | `HighFrequencyThrottler` | 16ms for ~60 per second |
| Chat messages | `ConcurrentAsyncThrottler` | `enqueue` |
| Auto-save | `ConcurrentAsyncThrottler` | `keepLatest` |
| Analytics | `BatchThrottler` | `maxWait` |

---

## Memory Management

With `EventLimiterMixin`, every new ID creates a limiter that stays until it is removed:

```dart
class FeedController with EventLimiterMixin {
  void onLike(String postId) {
    debounce('like_$postId', () => api.like(postId)); // one limiter per post
  }

  void onPostDeleted(String postId) => remove('like_$postId');
}
```

Limiters that were not used for 10 minutes are removed once there are more than 100, so this does not grow forever. Both values can be changed with `DebounceThrottleConfig.init`.

Do not share one ID between different items: with `debounce('like', ...)`, liking a second post within the delay would cancel the first like.

---

## Common Mistakes

```dart
class _FormState extends State<FormPage> {
  // DO create limiters once, not in build()
  final _throttler = Throttler(duration: const Duration(milliseconds: 500));

  // DO dispose what you created
  @override
  void dispose() {
    _throttler.dispose();
    super.dispose();
  }

  // DO use wrap() where a VoidCallback is expected
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: _throttler.wrap(() => openDetails()),
        child: const Text('Details'),
      );
}
```

- **Different work, different ID.** `debounce('action', search)` and `debounce('action', validate)` cancel each other.
- **Show that a button is busy.** A tap that is dropped without feedback looks like a bug.
- **Update state after the `await`, not inside the action.** The action runs to its end even when its result is outdated.
- **Know what `maxDuration` does.** It unlocks the limiter but does not stop the action. See the [FAQ](../FAQ.md#what-does-maxduration-do).
