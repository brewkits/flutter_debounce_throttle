import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// Like [test], but timers and delays run on virtual time.
///
/// The result does not depend on how busy the machine is, and waiting costs
/// nothing. `DateTime.now()` and `Stopwatch` are not faked: tests that measure
/// elapsed time (metrics, `RateLimiter`, `HighFrequencyThrottler`) use [test].
void testVirtual(String description, FutureOr<void> Function() body) =>
    test(description, () => runVirtual(body));

/// Runs [body] to its end on virtual time and rethrows its error, if any.
void runVirtual(FutureOr<void> Function() body) {
  fakeAsync((async) {
    var done = false;
    Object? error;
    StackTrace? stackTrace;

    Future<void>.sync(body).then<void>(
      (_) => done = true,
      onError: (Object e, StackTrace s) {
        error = e;
        stackTrace = s;
        done = true;
      },
    );

    async.flushMicrotasks();
    const limit = Duration(minutes: 10);
    while (!done && async.elapsed < limit) {
      if (async.pendingTimers.isEmpty) {
        fail('The test waits for something that can never happen.');
      }
      async.elapse(const Duration(milliseconds: 1));
    }
    if (error != null) Error.throwWithStackTrace(error!, stackTrace!);
    if (!done) fail('The test did not finish within $limit of virtual time.');
  });
}
