import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

class _Controller with EventLimiterMixin {}

const _target = Key('target');

Widget _app(Widget child) => MaterialApp(
      home: Scaffold(body: Center(child: child)),
    );

Widget _box() => Container(
      key: _target,
      width: 200,
      height: 200,
      color: Colors.blue,
    );

Future<void> _tap(WidgetTester tester) async {
  await tester.tap(find.byKey(_target));
  await tester.pump();
}

void main() {
  test('EventLimiterMixin.cancel(id) unlocks a throttled id', () {
    final controller = _Controller();
    addTearDown(controller.cancelAll);
    var calls = 0;

    controller.throttle('id', () => calls++);
    controller.cancel('id');
    controller.throttle('id', () => calls++);

    expect(calls, 2);
  });

  group('ThrottledGestureDetector', () {
    testWidgets('delivers a complete tap sequence, then blocks the next one',
        (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        onTapDown: (_) => log.add('down'),
        onTapUp: (_) => log.add('up'),
        onTap: () => log.add('tap'),
        child: _box(),
      )));

      await _tap(tester);
      expect(log, ['down', 'up', 'tap']);

      await _tap(tester);
      expect(log, ['down', 'up', 'tap'], reason: 'second tap is throttled');

      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester);
      expect(log, ['down', 'up', 'tap', 'down', 'up', 'tap']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('window starts on release, so a slow press is still protected',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        onTap: () => taps++,
        child: _box(),
      )));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byKey(_target)));
      await tester.pump(const Duration(milliseconds: 800));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
      await _tap(tester);

      expect(taps, 1);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a cancelled tap does not consume the throttle window',
        (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        onTapDown: (_) => log.add('down'),
        onTapCancel: () => log.add('cancel'),
        onTap: () => log.add('tap'),
        child: _box(),
      )));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byKey(_target)));
      await tester.pump(const Duration(milliseconds: 150));
      await gesture.moveBy(const Offset(60, 0));
      await gesture.up();
      await tester.pump();
      await _tap(tester);

      expect(log, ['down', 'cancel', 'down', 'tap']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('long press delivers start and end', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        onLongPressStart: (_) => log.add('start'),
        onLongPress: () => log.add('press'),
        onLongPressEnd: (_) => log.add('end'),
        onLongPressUp: () => log.add('up'),
        child: _box(),
      )));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byKey(_target)));
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.up();
      await tester.pump(const Duration(seconds: 1));

      expect(log, unorderedEquals(['start', 'press', 'end', 'up']));
      expect(log.first, 'start');
    });

    testWidgets('tap handlers do not block a long press', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        onTapDown: (_) => log.add('down'),
        onTapCancel: () => log.add('cancel'),
        onLongPress: () => log.add('long press'),
        child: _box(),
      )));

      await tester.longPress(find.byKey(_target));
      await tester.pump(const Duration(seconds: 1));

      expect(log, ['down', 'cancel', 'long press']);
    });

    testWidgets('onLongPress is throttled', (tester) async {
      var presses = 0;
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        discreteDuration: const Duration(seconds: 5),
        onLongPress: () => presses++,
        child: _box(),
      )));

      await tester.longPress(find.byKey(_target));
      await tester.longPress(find.byKey(_target));
      expect(presses, 1);

      await tester.pump(const Duration(seconds: 6));
      await tester.longPress(find.byKey(_target));
      expect(presses, 2);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('onDoubleTap is throttled', (tester) async {
      var doubleTaps = 0;
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        discreteDuration: const Duration(seconds: 5),
        onDoubleTap: () => doubleTaps++,
        child: _box(),
      )));

      Future<void> doubleTap() async {
        await _tap(tester);
        await tester.pump(const Duration(milliseconds: 100));
        await _tap(tester);
        await tester.pump(const Duration(milliseconds: 500));
      }

      await doubleTap();
      await doubleTap();
      expect(doubleTaps, 1);

      await tester.pump(const Duration(seconds: 6));
      await doubleTap();
      expect(doubleTaps, 2);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('secondary tap delivers its whole sequence', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(ThrottledGestureDetector(
        onSecondaryTapDown: (_) => log.add('down'),
        onSecondaryTap: () => log.add('tap'),
        child: _box(),
      )));

      await tester.tap(find.byKey(_target), buttons: 2);
      await tester.pump(const Duration(seconds: 1));

      expect(log, ['down', 'tap']);
    });

    testWidgets('survives duration changes and applies the new values',
        (tester) async {
      var taps = 0;
      Widget build(Duration discrete, Duration continuous) =>
          _app(ThrottledGestureDetector(
            discreteDuration: discrete,
            continuousDuration: continuous,
            onTap: () => taps++,
            onPanUpdate: (_) {},
            child: _box(),
          ));

      await tester.pumpWidget(
          build(const Duration(seconds: 10), const Duration(milliseconds: 16)));
      await tester.pumpWidget(build(
          const Duration(milliseconds: 100), const Duration(milliseconds: 8)));
      expect(tester.takeException(), isNull);

      await _tap(tester);
      await tester.pump(const Duration(milliseconds: 150));
      await _tap(tester);
      expect(taps, 2);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('ConcurrentAsyncThrottledBuilder: no onSuccess for dropped taps',
      (tester) async {
    var runs = 0;
    var successes = 0;
    final gate = Completer<void>();
    await tester.pumpWidget(_app(ConcurrentAsyncThrottledBuilder(
      onPressed: () {
        runs++;
        return gate.future;
      },
      onSuccess: () => successes++,
      builder: (_, callback, __, ___) =>
          GestureDetector(onTap: callback, child: _box()),
    )));

    await _tap(tester);
    await _tap(tester);
    await _tap(tester);
    expect(runs, 1);
    expect(successes, 0, reason: 'nothing has finished yet');

    gate.complete();
    await tester.pump();
    expect(successes, 1);
  });

  testWidgets('documented payment pattern: slow request is charged once',
      (tester) async {
    var payments = 0;
    Future<void> processPayment() async {
      payments++;
      await Future<void>.delayed(const Duration(seconds: 3));
    }

    await tester.pumpWidget(_app(AsyncThrottledCallbackBuilder(
      onPressed: processPayment,
      builder: (context, pay, isLoading) => ElevatedButton(
        key: _target,
        onPressed: isLoading ? null : pay,
        child: isLoading
            ? const CircularProgressIndicator()
            : const Text('Pay \$99'),
      ),
    )));

    await _tap(tester);
    await tester.pump(const Duration(milliseconds: 600));
    await _tap(tester);
    expect(payments, 1);
    expect(
      tester.widget<ElevatedButton>(find.byKey(_target)).onPressed,
      isNull,
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await _tap(tester);
    expect(payments, 2, reason: 'usable again after completion');
    await tester.pump(const Duration(seconds: 4));
  });
}
