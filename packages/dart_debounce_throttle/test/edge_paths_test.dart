import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  group('ConcurrentAsyncThrottler', () {
    testVirtual('enqueue: a failing call rejects itself, not the queue',
        () async {
      final throttler = ConcurrentAsyncThrottler(mode: ConcurrencyMode.enqueue);
      final failing = throttler.call(() async => throw StateError('one'));
      final next = throttler.call(() async {});
      await expectLater(failing, throwsStateError);
      expect((await next).isExecuted, isTrue);
    });

    for (final mode in ConcurrencyMode.values) {
      testVirtual('${mode.name}: isLocked and pendingCount follow the work',
          () async {
        final throttler = ConcurrentAsyncThrottler(mode: mode);
        expect(throttler.pendingCount, 0);
        final onTap = throttler.wrap(() => Future<void>.delayed(_ms * 20))!;
        onTap();
        await Future<void>.delayed(_ms);
        expect(throttler.isLocked, isTrue);
        expect(throttler.pendingCount, 1);
        await Future<void>.delayed(_ms * 30);
        expect(throttler.isLocked, isFalse);
        expect(throttler.pendingCount, 0);
        throttler.dispose();
      });
    }

    test('wrap(null) keeps a button disabled', () {
      expect(ConcurrentAsyncThrottler().wrap(null), isNull);
    });
  });

  group('errors', () {
    test('AsyncThrottler, disabled: onError is called and error rethrown',
        () async {
      final errors = <Object>[];
      final throttler = AsyncThrottler(
        enabled: false,
        resetOnError: true,
        onError: (e, _) {
          errors.add(e);
          throw StateError('handler is broken too');
        },
      );
      await expectLater(
        throttler.call(() async => throw const FormatException()),
        throwsFormatException,
      );
      expect(errors.single, isA<FormatException>());
    });

    test('AsyncThrottler: a broken onError does not hide the error', () async {
      final throttler =
          AsyncThrottler(onError: (_, __) => throw StateError(''));
      await expectLater(
        throttler.call(() async => throw const FormatException()),
        throwsFormatException,
      );
      expect(throttler.isLocked, isFalse);
    });

    test('AsyncDebouncer, disabled: error is rethrown', () async {
      final debouncer = AsyncDebouncer(enabled: false, resetOnError: true);
      await expectLater(
        debouncer.call(() async => throw const FormatException()),
        throwsFormatException,
      );
    });

    test('BatchThrottler keeps working after a failed batch', () {
      var batches = 0;
      final batcher = BatchThrottler(
        duration: _ms * 10,
        onBatchExecute: (_) {
          batches++;
          if (batches == 1) throw StateError('first');
        },
      );
      batcher.call(() {});
      expect(batcher.flush, throwsStateError);
      batcher.call(() {});
      batcher.flush();
      expect(batches, 2);
    });

    test('CancellationException names its reason', () {
      expect(CancellationException('stop').toString(), contains('stop'));
    });
  });

  testVirtual('AsyncDebouncer drops the result of a superseded run', () async {
    final debouncer = AsyncDebouncer(duration: _ms * 10);
    final old = debouncer.call(() async {
      await Future<void>.delayed(_ms * 50);
      return 'old';
    });
    await Future<void>.delayed(_ms * 20);
    final fresh = debouncer.call(() async => 'new');
    expect((await old).isCancelled, isTrue);
    expect((await fresh).value, 'new');
    await Future<void>.delayed(_ms * 50);
  });

  group('Stream extensions', () {
    for (final (name, limit) in [
      ('debounce', (Stream<int> s) => s.debounce(_ms)),
      ('throttle', (Stream<int> s) => s.throttle(_ms)),
    ]) {
      test('$name forwards pause, resume, errors and done', () async {
        final source = StreamController<int>();
        final events = <Object>[];
        final finished = Completer<void>();
        final subscription = limit(source.stream).listen(
          events.add,
          onError: events.add,
          onDone: finished.complete,
        );
        subscription.pause();
        await Future<void>.delayed(Duration.zero);
        expect(source.isPaused, isTrue);
        subscription.resume();
        expect(source.isPaused, isFalse);

        source.addError('oops');
        source.add(1);
        await source.close();
        await finished.future;
        expect(events, ['oops', 1]);
      });
    }
  });
}
