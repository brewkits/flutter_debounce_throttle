import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

const _ms = Duration(milliseconds: 1);
const _long = Duration(seconds: 30);

/// Runs once at the start and once 100ms later; with the long first duration
/// still in effect the second run would not happen.
Future<void> _expectNewDurationIsUsed(
  WidgetTester tester,
  Widget Function(Duration) build,
  void Function() trigger,
  int Function() count,
) async {
  await tester.pumpWidget(build(_long));
  await tester.pumpWidget(build(_ms * 50));
  for (var i = 0; i < 2; i++) {
    trigger();
    await tester.pump(_ms * 100);
  }
  expect(count(), 2);
}

void main() {
  group('builders with a wrap function', () {
    testWidgets('ThrottledBuilder', (tester) async {
      var count = 0;
      late VoidCallback run;
      await _expectNewDurationIsUsed(
        tester,
        (d) => ThrottledBuilder(
          duration: d,
          builder: (_, throttle) {
            run = throttle(() => count++)!;
            expect(throttle(null), isNull);
            return const SizedBox();
          },
        ),
        () {
          run();
          run();
        },
        () => count,
      );
    });

    testWidgets('DebouncedBuilder', (tester) async {
      var count = 0;
      late VoidCallback run;
      await _expectNewDurationIsUsed(
        tester,
        (d) => DebouncedBuilder(
          duration: d,
          builder: (_, debounce) {
            run = debounce(() => count++)!;
            return const SizedBox();
          },
        ),
        () {
          run();
          run();
        },
        () => count,
      );
    });

    testWidgets('AsyncDebouncedBuilder', (tester) async {
      var count = 0;
      late void Function(Future<void> Function()) debounce;
      await _expectNewDurationIsUsed(
        tester,
        (d) => AsyncDebouncedBuilder(
          duration: d,
          builder: (_, wrap) {
            debounce = wrap;
            return const SizedBox();
          },
        ),
        () {
          debounce(() async => count++);
          debounce(() async => count++);
        },
        () => count,
      );
    });

    testWidgets('AsyncThrottledBuilder uses a changed maxDuration',
        (tester) async {
      var count = 0;
      late VoidCallback run;
      await _expectNewDurationIsUsed(
        tester,
        (d) => AsyncThrottledBuilder(
          maxDuration: d,
          builder: (_, throttle) {
            run = throttle(() {
              count++;
              return Completer<void>().future; // hangs
            })!;
            return const SizedBox();
          },
        ),
        () => run(),
        () => count,
      );
    });
  });

  testWidgets('AsyncThrottledCallback uses a changed maxDuration',
      (tester) async {
    var count = 0;
    VoidCallback? run;
    await _expectNewDurationIsUsed(
      tester,
      (d) => AsyncThrottledCallback(
        maxDuration: d,
        onPressed: () {
          count++;
          return Completer<void>().future;
        },
        builder: (_, callback) {
          run = callback;
          return const SizedBox();
        },
      ),
      () => run!(),
      () => count,
    );
  });

  testWidgets('a null callback disables the control', (tester) async {
    final seen = <Object?>[];
    Widget add(Object? callback) {
      seen.add(callback);
      return const SizedBox();
    }

    await tester.pumpWidget(Column(children: [
      ThrottledCallback(onPressed: null, builder: (_, c) => add(c)),
      DebouncedCallback(onChanged: null, builder: (_, c) => add(c)),
      AsyncDebouncedCallback(onChanged: null, builder: (_, c) => add(c)),
      AsyncThrottledCallback(onPressed: null, builder: (_, c) => add(c)),
      DebouncedQueryBuilder<int>(onQuery: null, builder: (_, c, __) => add(c)),
      AsyncThrottledCallbackBuilder(
          onPressed: null, builder: (_, c, __) => add(c)),
      ConcurrentAsyncThrottledBuilder(
          onPressed: null, builder: (_, c, __, ___) => add(c)),
    ]));
    expect(seen, List<Object?>.filled(7, null));
  });

  group('errors reach onError and end the loading state', () {
    testWidgets('DebouncedQueryBuilder', (tester) async {
      final errors = <Object>[];
      late void Function(String) search;
      var loading = false;
      await tester.pumpWidget(DebouncedQueryBuilder<int>(
        duration: _ms * 10,
        onQuery: (_) async => throw StateError('offline'),
        onError: (e, _) => errors.add(e),
        builder: (_, callback, isLoading) {
          search = callback!;
          loading = isLoading;
          return const SizedBox();
        },
      ));
      search('a');
      await tester.pump(_ms * 20);
      await tester.pump();
      expect(errors, hasLength(1));
      expect(loading, isFalse);
    });

    testWidgets('AsyncThrottledCallbackBuilder', (tester) async {
      final errors = <Object>[];
      var successes = 0;
      late VoidCallback press;
      var loading = false;
      Widget build(Duration? maxDuration) => AsyncThrottledCallbackBuilder(
            maxDuration: maxDuration,
            onPressed: () async => throw StateError('declined'),
            onError: (e, _) => errors.add(e),
            onSuccess: () => successes++,
            builder: (_, callback, isLoading) {
              press = callback!;
              loading = isLoading;
              return const SizedBox();
            },
          );
      await tester.pumpWidget(build(null));
      await tester.pumpWidget(build(_long)); // also: changed maxDuration
      press();
      await tester.pump(_ms);
      await tester.pump();
      expect((errors.length, successes, loading), (1, 0, false));
    });

    testWidgets('ConcurrentAsyncThrottledBuilder', (tester) async {
      final errors = <Object>[];
      late VoidCallback press;
      var state = (true, -1);
      await tester.pumpWidget(ConcurrentAsyncThrottledBuilder(
        onPressed: () async => throw StateError('declined'),
        onError: (e, _) => errors.add(e),
        builder: (_, callback, isLoading, pending) {
          press = callback!;
          state = (isLoading, pending);
          return const SizedBox();
        },
      ));
      press();
      await tester.pump(_ms);
      await tester.pump();
      expect(errors, hasLength(1));
      expect(state, (false, 0));
    });
  });

  testWidgets('ConcurrentAsyncThrottledBuilder applies a changed mode',
      (tester) async {
    var runs = 0;
    late VoidCallback press;
    Widget build(ConcurrencyMode mode) => ConcurrentAsyncThrottledBuilder(
          mode: mode,
          onPressed: () {
            runs++;
            return Future<void>.delayed(_ms * 20);
          },
          builder: (_, callback, __, ___) {
            press = callback!;
            return const SizedBox();
          },
        );
    await tester.pumpWidget(build(ConcurrencyMode.drop));
    press();
    press();
    await tester.pump(_ms * 100);
    expect(runs, 1);

    await tester.pumpWidget(build(ConcurrencyMode.enqueue));
    press();
    press();
    await tester.pump(_ms * 30);
    await tester.pump(_ms * 30);
    expect(runs, 3);
  });

  group('stream listeners', () {
    for (final (name, build)
        in <(String, Widget Function(Stream<int>, Duration, List<Object>))>[
      (
        'StreamSafeListener',
        (s, d, log) => StreamSafeListener<int>(
              stream: s,
              onData: log.add,
              onError: (e, _) => log.add(e),
              child: const SizedBox(),
            )
      ),
      (
        'StreamDebounceListener',
        (s, d, log) => StreamDebounceListener<int>(
              stream: s,
              duration: d,
              onData: log.add,
              onError: (e, _) => log.add(e),
              child: const SizedBox(),
            )
      ),
      (
        'StreamThrottleListener',
        (s, d, log) => StreamThrottleListener<int>(
              stream: s,
              duration: d,
              onData: log.add,
              onError: (e, _) => log.add(e),
              child: const SizedBox(),
            )
      ),
    ]) {
      testWidgets('$name follows a new stream and duration', (tester) async {
        final first = StreamController<int>();
        final second = StreamController<int>();
        final log = <Object>[];

        await tester.pumpWidget(build(first.stream, _long, log));
        await tester.pumpWidget(build(second.stream, _ms * 20, log));
        expect(first.hasListener, isFalse);
        for (final event in [1, 2]) {
          second.add(event);
          await tester.pump();
          await tester.pump(_ms * 50);
        }
        second.addError('oops');
        await tester.pump();
        expect(log, [1, 2, 'oops']);

        await tester.pumpWidget(const SizedBox());
        expect(second.hasListener, isFalse);
      });
    }
  });

  testWidgets(
    'no widget leaks after being removed',
    experimentalLeakTesting: LeakTesting.settings.withTrackedAll(),
    (tester) async {
      final stream = StreamController<int>.broadcast();
      const box = SizedBox(width: 20, height: 20);
      await tester.pumpWidget(MaterialApp(
        home: Material(
          child: Column(children: [
            ThrottledInkWell(onTap: () {}, child: box),
            ThrottledTapWidget(onTap: () {}, child: box),
            DebouncedTapWidget(onTap: () {}, child: box),
            ThrottledGestureDetector(onTap: () {}, child: box),
            StreamSafeListener<int>(
                stream: stream.stream, onData: (_) {}, child: box),
            StreamDebounceListener<int>(
                stream: stream.stream, onData: (_) {}, child: box),
            StreamThrottleListener<int>(
                stream: stream.stream, onData: (_) {}, child: box),
          ]),
        ),
      ));
      stream.add(1);
      await tester.tap(find.byType(ThrottledInkWell));
      await tester.tap(find.byType(DebouncedTapWidget));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      expect(stream.hasListener, isFalse);
      // A timer that is still pending would fail this test on exit.
    },
  );
}
