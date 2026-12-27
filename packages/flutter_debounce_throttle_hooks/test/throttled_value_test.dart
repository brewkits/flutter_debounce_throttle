import 'package:flutter/widgets.dart';
import 'package:flutter_debounce_throttle_hooks/flutter_debounce_throttle_hooks.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ms = Duration(milliseconds: 1);
  int? shown;
  Widget build(int value, {Duration? duration}) => HookBuilder(builder: (_) {
        shown = useThrottledValue(value, duration: duration ?? ms * 50);
        return const SizedBox();
      });

  testWidgets('useThrottledValue ends on the latest value', (tester) async {
    await tester.pumpWidget(build(1));
    await tester.pumpWidget(build(2));
    await tester.pumpWidget(build(3));
    expect(shown, 1);
    await tester.pump(ms * 60);
    await tester.pump();
    expect(shown, 3);
  });

  testWidgets('useThrottledValue keeps the value when duration changes',
      (tester) async {
    await tester.pumpWidget(build(1, duration: const Duration(minutes: 1)));
    await tester.pumpWidget(build(2, duration: const Duration(minutes: 1)));
    await tester.pumpWidget(build(2, duration: ms * 10));
    await tester.pump(ms * 20);
    expect(shown, 2);
  });
}
