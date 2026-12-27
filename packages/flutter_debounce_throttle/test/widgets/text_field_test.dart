import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

const _wait = Duration(milliseconds: 300);

void main() {
  late List<String> events;
  setUp(() => events = []);

  Future<void> pump(
    WidgetTester tester, {
    String name = 'changed',
    Duration? duration = _wait,
    TextEditingController? controller,
    bool listen = true,
  }) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: DebouncedTextField(
            duration: duration,
            controller: controller,
            onChanged: listen ? (text) => events.add('$name $text') : null,
            onSubmitted: (text) => events.add('submitted $text'),
          ),
        ),
      ));

  final field = find.byType(TextField);

  testWidgets('calls onChanged once, after the pause', (tester) async {
    await pump(tester);
    await tester.enterText(field, 'd');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(field, 'da');
    await tester.pump(const Duration(milliseconds: 299));
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(events, ['changed da']);
  });

  testWidgets('delivers an empty text too', (tester) async {
    await pump(tester);
    await tester.enterText(field, 'a');
    await tester.pump(_wait);
    await tester.enterText(field, '');
    await tester.pump(_wait);
    expect(events, ['changed a', 'changed ']);
  });

  testWidgets('delivers the current text if the controller was cleared',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pump(tester, controller: controller);
    await tester.enterText(field, 'old');
    controller.clear();
    await tester.pump(_wait);
    expect(events, ['changed ']);
  });

  testWidgets('ignores changes made through the controller', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pump(tester, controller: controller);
    controller.text = 'set by code';
    await tester.pump(_wait);
    expect(events, isEmpty);
  });

  testWidgets('follows a new controller', (tester) async {
    final first = TextEditingController(text: 'first');
    final second = TextEditingController(text: 'second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await pump(tester, controller: first);
    await pump(tester, controller: second);
    expect(find.text('second'), findsOneWidget);
    await tester.enterText(field, 'typed');
    await tester.pump(_wait);
    expect(events, ['changed typed']);
    expect(first.text, 'first');
  });

  testWidgets('submitting runs a pending call first, and only once',
      (tester) async {
    await pump(tester);
    await tester.enterText(field, 'dart');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(events, ['changed dart', 'submitted dart']);
    await tester.pump(_wait);
    expect(events, hasLength(2));
  });

  testWidgets('submitting without a pending call does not repeat it',
      (tester) async {
    await pump(tester);
    await tester.enterText(field, 'dart');
    await tester.pump(_wait);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(events, ['changed dart', 'submitted dart']);
  });

  testWidgets('uses the newest callback', (tester) async {
    await pump(tester, name: 'old');
    await tester.enterText(field, 'a');
    await pump(tester, name: 'new');
    await tester.pump(_wait);
    expect(events, ['new a']);
  });

  testWidgets('a new duration keeps the pending call', (tester) async {
    await pump(tester);
    await tester.enterText(field, 'a');
    await pump(tester, duration: const Duration(seconds: 1));
    await tester.pump(_wait);
    expect(events, ['changed a']);

    await tester.enterText(field, 'b');
    await tester.pump(const Duration(milliseconds: 999));
    expect(events, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(events.last, 'changed b');

    await pump(tester, duration: null);
    await tester.enterText(field, 'c');
    await tester.pump(Debouncer.defaultDuration);
    expect(events.last, 'changed c');
  });

  testWidgets('drops a pending call when removed', (tester) async {
    await pump(tester);
    await tester.enterText(field, 'a');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(_wait);
    expect(events, isEmpty);
  });

  testWidgets('works without onChanged', (tester) async {
    await pump(tester, listen: false);
    await tester.enterText(field, 'a');
    await tester.pump(_wait);
    expect(events, isEmpty);
  });

  testWidgets('looks like a TextField by default', (tester) async {
    await pump(tester);
    expect(tester.widget<TextField>(field).decoration, const InputDecoration());
  });
}
