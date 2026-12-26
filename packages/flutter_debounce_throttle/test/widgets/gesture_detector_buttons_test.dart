import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

const _box = ColoredBox(
  color: Color(0xFF2196F3),
  child: SizedBox(width: 200, height: 200),
);

Future<void> _show(WidgetTester tester, Widget detector) =>
    tester.pumpWidget(Center(child: detector));

Offset _center(WidgetTester tester) =>
    tester.getCenter(find.byType(ThrottledGestureDetector));

void main() {
  testWidgets('middle button taps are throttled as one gesture',
      (tester) async {
    final log = <String>[];
    await _show(
      tester,
      ThrottledGestureDetector(
        onTertiaryTapDown: (_) => log.add('down'),
        onTertiaryTapUp: (_) => log.add('up'),
        onTertiaryTapCancel: () => log.add('cancel'),
        child: _box,
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(_center(tester), buttons: kTertiaryButton);
      await tester.pump();
    }
    expect(log, ['down', 'up']);
  });

  testWidgets('a cancelled tap of any button is reported', (tester) async {
    final log = <String>[];
    await _show(
      tester,
      ThrottledGestureDetector(
        onSecondaryTapDown: (_) => log.add('down2'),
        onSecondaryTapCancel: () => log.add('cancel2'),
        onTertiaryTapDown: (_) => log.add('down3'),
        onTertiaryTapCancel: () => log.add('cancel3'),
        child: _box,
      ),
    );
    for (final button in [kSecondaryButton, kTertiaryButton]) {
      final gesture =
          await tester.startGesture(_center(tester), buttons: button);
      await tester.pump(kPressTimeout);
      await gesture.moveBy(const Offset(0, 80));
      await gesture.up();
      await tester.pump();
    }
    expect(log, ['down2', 'cancel2', 'down3', 'cancel3']);
  });

  testWidgets('secondary long press is reported in full or not at all',
      (tester) async {
    final log = <String>[];
    await _show(
      tester,
      ThrottledGestureDetector(
        onSecondaryLongPressStart: (_) => log.add('start'),
        onSecondaryLongPress: () => log.add('press'),
        onSecondaryLongPressMoveUpdate: (_) => log.add('move'),
        onSecondaryLongPressUp: () => log.add('released'),
        onSecondaryLongPressEnd: (_) => log.add('end'),
        discreteDuration: const Duration(minutes: 1),
        child: _box,
      ),
    );
    for (var i = 0; i < 2; i++) {
      final gesture =
          await tester.startGesture(_center(tester), buttons: kSecondaryButton);
      await tester.pump(kLongPressTimeout * 2);
      await gesture.moveBy(const Offset(5, 0));
      await gesture.up();
      await tester.pump();
    }
    expect(log.toSet(), {'start', 'press', 'move', 'released', 'end'});
    expect(log, hasLength(5), reason: 'the second gesture is blocked whole');
  });

  testWidgets('a pan that loses to a tap is reported as cancelled',
      (tester) async {
    final log = <String>[];
    await _show(
      tester,
      ThrottledGestureDetector(
        continuousDuration: const Duration(minutes: 1),
        onPanDown: (_) => log.add('down'),
        onPanUpdate: (_) => log.add('update'),
        onPanCancel: () => log.add('cancel'),
        onPanEnd: (_) => log.add('end'),
        onTap: () => log.add('tap'),
        child: _box,
      ),
    );
    await tester.tapAt(_center(tester));
    expect(log, unorderedEquals(['down', 'cancel', 'tap']));
  });

  testWidgets('double tap cancel and force press go through the gate',
      (tester) async {
    final log = <String>[];
    await _show(
      tester,
      ThrottledGestureDetector(
        onDoubleTapDown: (_) => log.add('double down'),
        onDoubleTap: () => log.add('double'),
        onDoubleTapCancel: () => log.add('double cancel'),
        onForcePressStart: (_) => log.add('force start'),
        onForcePressPeak: (_) => log.add('force peak'),
        onForcePressEnd: (_) => log.add('force end'),
        child: _box,
      ),
    );
    final detector =
        tester.widget<GestureDetector>(find.byType(GestureDetector));
    final force = ForcePressDetails(globalPosition: Offset.zero, pressure: 1);
    for (var i = 0; i < 2; i++) {
      detector.onForcePressStart!(force);
      detector.onForcePressPeak!(force);
      detector.onForcePressEnd!(force);
    }
    expect(log, ['force start', 'force peak', 'force end']);

    log.clear();
    detector.onDoubleTapDown!(TapDownDetails());
    detector.onDoubleTapCancel!();
    detector.onDoubleTapDown!(TapDownDetails());
    detector.onDoubleTap!();
    expect(log, ['double down', 'double cancel', 'double down', 'double']);
  });
}
