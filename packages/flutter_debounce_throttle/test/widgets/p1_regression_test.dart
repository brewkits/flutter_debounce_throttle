import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

class _Controller with EventLimiterMixin {}

const _ms = Duration(milliseconds: 1);
const _target = Key('target');

Widget _app(Widget child) => MaterialApp(
      home: Scaffold(body: Center(child: child)),
    );

Widget _box() => Container(
      key: _target,
      width: 300,
      height: 300,
      color: Colors.blue,
    );

Future<void> _tap(WidgetTester tester) async {
  await tester.tap(find.byKey(_target));
  await tester.pump();
}

void main() {
  group('EventLimiterMixin', () {
    tearDown(DebounceThrottleConfig.reset);

    testWidgets('a new duration for an existing ID is applied', (tester) async {
      final controller = _Controller();
      var calls = 0;
      controller.debounce('x', () => calls++, duration: _ms * 50);
      await tester.pump(_ms * 60);
      controller.debounce('x', () => calls++, duration: _ms * 500);
      await tester.pump(_ms * 100);
      expect(calls, 1);
      controller.debounce('x', () => calls++); // keeps 500ms
      await tester.pump(_ms * 100);
      expect(calls, 1);
      await tester.pump(_ms * 500);
      expect(calls, 2);
    });

    testWidgets('no background timer for a few IDs, so nothing is retained',
        (tester) async {
      // A pending periodic timer would fail this test on exit.
      _Controller().debounce('late call after dispose', () {}, duration: _ms);
      await tester.pump(_ms * 5);
    });

    testWidgets('the cleanup timer stops once the count is back to normal',
        (tester) async {
      DebounceThrottleConfig.init(
        limiterAutoCleanupTTL: Duration.zero,
        limiterAutoCleanupThreshold: 5,
      );
      final controller = _Controller();
      for (var i = 0; i < 10; i++) {
        controller.debounce('id$i', () {}, duration: _ms);
      }
      await tester.runAsync(() => Future<void>.delayed(_ms * 5));
      await tester.pump(const Duration(minutes: 1));
      expect(controller.totalLimitersCount, 0);
      // Again: a timer that is still active would fail this test on exit.
    });

    testWidgets('cleanupInactive keeps running work and its bookkeeping',
        (tester) async {
      final controller = _Controller();
      String? result;
      unawaited(controller.debounceAsync('x', () async {
        await Future<void>.delayed(_ms * 100);
        return 'done';
      }, duration: _ms * 10).then((r) => result = r.value));
      controller.debounce('y', () {}, duration: _ms);
      controller.throttle('y', () {}, duration: _ms * 500);
      await tester.pump(_ms * 20);

      expect(controller.cleanupInactive(), 1);
      expect(controller.testThrottlersLastUsed, contains('y'));
      await tester.pump(_ms * 100);
      expect(result, 'done');
      controller.cancelAll();
    });
  });

  group('DebouncedQueryBuilder', () {
    testWidgets('a null result ends loading and is delivered', (tester) async {
      late void Function(String) search;
      var loading = false;
      final results = <int?>[];
      await tester.pumpWidget(_app(DebouncedQueryBuilder<int?>(
        duration: _ms * 50,
        onQuery: (_) async => null,
        onResult: results.add,
        builder: (_, callback, isLoading) {
          search = callback!;
          loading = isLoading;
          return _box();
        },
      )));

      search('a');
      await tester.pump();
      expect(loading, isTrue);
      await tester.pump(_ms * 60);
      await tester.pump();
      expect(loading, isFalse);
      expect(results, [null]);
    });

    testWidgets('a stale response is ignored', (tester) async {
      late void Function(String) search;
      final results = <String>[];
      await tester.pumpWidget(_app(DebouncedQueryBuilder<String>(
        duration: _ms * 50,
        onQuery: (q) async {
          await Future<void>.delayed(q == 'old' ? _ms * 300 : _ms * 10);
          return q;
        },
        onResult: results.add,
        builder: (_, callback, __) {
          search = callback!;
          return _box();
        },
      )));

      search('old');
      await tester.pump(_ms * 60);
      search('new');
      await tester.pump(_ms * 60);
      await tester.pump(_ms * 400);
      expect(results, ['new']);
    });
  });

  group('DebouncedTextController', () {
    testWidgets('returning to the reported value drops the stale call',
        (tester) async {
      final calls = <String>[];
      final controller = DebouncedTextController(
        onChanged: calls.add,
        duration: _ms * 100,
      );
      addTearDown(controller.dispose);

      controller.textController.text = 'a';
      await tester.pump(_ms * 150);
      controller.textController.text = 'ab';
      await tester.pump(_ms * 20);
      controller.textController.text = 'a';
      await tester.pump(_ms * 300);
      expect(calls, ['a']);
    });

    testWidgets('moving the cursor does not restart the delay', (tester) async {
      final calls = <String>[];
      final controller = DebouncedTextController(
        onChanged: calls.add,
        duration: _ms * 100,
      );
      addTearDown(controller.dispose);

      controller.textController.text = 'abc';
      await tester.pump(_ms * 80);
      controller.textController.selection =
          const TextSelection.collapsed(offset: 1);
      await tester.pump(_ms * 30);
      expect(calls, ['abc']);
    });

    testWidgets('silent setText discards a pending call', (tester) async {
      final calls = <String>[];
      final controller = DebouncedTextController(
        onChanged: calls.add,
        duration: _ms * 100,
      );
      addTearDown(controller.dispose);

      controller.textController.text = 'typed';
      controller.setText('from server');
      await tester.pump(_ms * 200);
      expect(calls, isEmpty);
    });

    testWidgets('async: null result ends loading', (tester) async {
      final loading = <bool>[];
      final results = <int?>[];
      final controller = AsyncDebouncedTextController<int?>(
        onChanged: (_) async => null,
        onSuccess: results.add,
        onLoadingChanged: loading.add,
        duration: _ms * 50,
      );
      addTearDown(controller.dispose);

      controller.textController.text = 'a';
      await tester.pump(_ms * 60);
      expect(loading, [true, false]);
      expect(results, [null]);
    });

    testWidgets('async: returning to the reported value stops loading',
        (tester) async {
      final calls = <String>[];
      final controller = AsyncDebouncedTextController<String>(
        onChanged: (v) async {
          calls.add(v);
          return v;
        },
        duration: _ms * 50,
      );
      addTearDown(controller.dispose);

      controller.textController.text = 'a';
      expect(controller.isLoading, isTrue);
      controller.textController.text = '';
      expect(controller.isLoading, isFalse);
      await tester.pump(_ms * 100);
      expect(calls, isEmpty);
    });
  });

  group('ThrottledGestureDetector movement', () {
    testWidgets('skipped pan updates are merged, not lost', (tester) async {
      var reported = Offset.zero;
      Offset? start;
      final order = <String>[];
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        continuousDuration: const Duration(seconds: 10),
        onPanStart: (d) => start = d.globalPosition,
        onPanUpdate: (d) {
          reported += d.delta;
          order.add('update');
        },
        onPanEnd: (_) => order.add('end'),
        child: _box(),
      )));

      final center = tester.getCenter(find.byKey(_target));
      final gesture = await tester.startGesture(center);
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(3, 1));
      }
      await gesture.up();
      await tester.pump();

      expect(order, ['update', 'update', 'end']);
      expect(reported, center + const Offset(90, 30) - start!);
    });

    testWidgets('works for single-axis drags', (tester) async {
      var dx = 0.0;
      double? startX;
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        continuousDuration: const Duration(seconds: 10),
        onHorizontalDragStart: (d) => startX = d.globalPosition.dx,
        onHorizontalDragUpdate: (d) => dx += d.primaryDelta!,
        child: _box(),
      )));

      final center = tester.getCenter(find.byKey(_target));
      final gesture = await tester.startGesture(center);
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(4, 0));
      }
      await gesture.up();
      await tester.pump();
      expect(dx, center.dx + 80 - startX!);
    });

    testWidgets('scale updates add up too', (tester) async {
      var moved = Offset.zero;
      Offset? start;
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        continuousDuration: const Duration(seconds: 10),
        onScaleStart: (d) => start = d.focalPoint,
        onScaleUpdate: (d) => moved += d.focalPointDelta,
        onScaleEnd: (_) {},
        child: _box(),
      )));

      final center = tester.getCenter(find.byKey(_target));
      final gesture = await tester.startGesture(center);
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(4, 0));
      }
      await gesture.up();
      await tester.pump();
      expect(moved, center + const Offset(80, 0) - start!);
    });
  });

  group('AsyncThrottledCallbackBuilder', () {
    Widget build({
      Duration? maxDuration,
      required Future<void> Function() onPressed,
    }) =>
        _app(AsyncThrottledCallbackBuilder(
          maxDuration: maxDuration,
          onPressed: onPressed,
          builder: (_, callback, isLoading) => Column(children: [
            Text(isLoading ? 'loading' : 'idle'),
            GestureDetector(onTap: callback, child: _box()),
          ]),
        ));

    testWidgets('an explicit maxDuration unlocks a hung action',
        (tester) async {
      final gates = <Completer<void>>[];
      await tester.pumpWidget(build(
        maxDuration: _ms * 100,
        onPressed: () => (gates..add(Completer<void>())).last.future,
      ));

      await _tap(tester);
      await tester.pump(_ms * 150);
      expect(find.text('idle'), findsOneWidget);

      await _tap(tester);
      expect(gates, hasLength(2));
      gates.first.complete(); // the late first run must not end the second
      await tester.pump(_ms * 10);
      expect(find.text('loading'), findsOneWidget);
      gates.last.complete();
      await tester.pump(_ms * 10);
      expect(find.text('idle'), findsOneWidget);
    });

    testWidgets('without one it stays locked until the action ends',
        (tester) async {
      var runs = 0;
      await tester.pumpWidget(build(onPressed: () {
        runs++;
        return Future<void>.delayed(const Duration(minutes: 1));
      }));

      await _tap(tester);
      await tester.pump(const Duration(seconds: 30));
      await _tap(tester);
      expect(runs, 1);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('idle'), findsOneWidget);
    });
  });

  testWidgets('widgets pick up a changed duration', (tester) async {
    VoidCallback? call;
    void Function(String)? textCall;
    var count = 0;
    Widget none(VoidCallback? c) {
      call = c;
      return _box();
    }

    // Each builder gets a long duration first, then a short one.
    final builders = <String, Widget Function(Duration)>{
      'ThrottledCallback': (d) => ThrottledCallback(
          duration: d, onPressed: () => count++, builder: (_, c) => none(c)),
      'DebouncedCallback': (d) => DebouncedCallback(
          duration: d, onChanged: () => count++, builder: (_, c) => none(c)),
      'ThrottledInkWell': (d) =>
          ThrottledInkWell(duration: d, onTap: () => count++, child: _box()),
      'ThrottledTapWidget': (d) =>
          ThrottledTapWidget(duration: d, onTap: () => count++, child: _box()),
      'DebouncedTapWidget': (d) =>
          DebouncedTapWidget(duration: d, onTap: () => count++, child: _box()),
      'AsyncDebouncedCallback': (d) => AsyncDebouncedCallback(
          duration: d,
          onChanged: (_) => count++,
          builder: (_, c) {
            textCall = c;
            return _box();
          }),
      'DebouncedQueryBuilder': (d) => DebouncedQueryBuilder<int>(
          duration: d,
          onQuery: (_) async => count++,
          builder: (_, c, __) {
            textCall = c;
            return _box();
          }),
    };

    for (final MapEntry(key: name, value: build) in builders.entries) {
      call = textCall = null;
      count = 0;
      await tester.pumpWidget(_app(build(const Duration(seconds: 30))));
      await tester.pumpWidget(_app(build(_ms * 50)));
      for (var i = 0; i < 2; i++) {
        if (textCall != null) {
          textCall!('q$i');
        } else if (call != null) {
          call!();
        } else {
          await _tap(tester);
        }
        await tester.pump(_ms * 100);
      }
      expect(count, 2, reason: name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('stream listeners: null data, new stream and new duration',
      (tester) async {
    final first = StreamController<int?>();
    final second = StreamController<int?>();
    // Not awaited: close() only completes once somebody has listened.
    addTearDown(() => unawaited(first.close()));
    addTearDown(() => unawaited(second.close()));
    final log = <int?>[];
    Widget build(Stream<int?> stream, Duration duration) =>
        StreamDebounceListener<int?>(
          stream: stream,
          duration: duration,
          onData: log.add,
          child: const SizedBox(),
        );

    await tester.pumpWidget(build(first.stream, _ms * 100));
    first.add(null);
    await tester.pump();
    await tester.pump(_ms * 150);
    expect(log, [null]);

    first.add(1);
    await tester.pump();
    await tester.pumpWidget(build(second.stream, _ms * 20));
    await tester.pump(_ms * 150);
    expect(log, [null], reason: 'pending value of the old stream is dropped');

    second.add(2);
    await tester.pump();
    await tester.pump(_ms * 30);
    expect(log, [null, 2]);
  });
}
