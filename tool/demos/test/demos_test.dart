// Each scenario checks an example app, and records its GIF when run by
// tool/demos/record.sh. An overflow or an exception fails the test.

import 'package:example/main.dart' as all;
import 'package:example/web_demo.dart' as before_after;
import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle_example/main.dart' as widgets;
import 'package:flutter_debounce_throttle_hooks_example/main.dart' as hooks;
import 'package:flutter_debounce_throttle_riverpod_example/main.dart' as river;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recorder.dart';

void main() {
  final field = find.byType(TextField);

  /// The number on the card with this label.
  String stat(String label) {
    final column = find.ancestor(
      of: find.text(label),
      matching: find.byType(Column),
    );
    return (find
            .descendant(of: column.first, matching: find.byType(Text))
            .evaluate()
            .first
            .widget as Text)
        .data!;
  }

  void scenario(String name, Future<void> Function(Recorder) run) =>
      testWidgets(name, (tester) async {
        final recorder = Recorder(tester, name);
        await run(recorder);
        await recorder.close();
      });

  scenario('demo_before_after', (r) async {
    await r.open(
      const before_after.WebDemoApp(),
      size: const Size(900, 560),
    );
    Finder inside(Type demo, Finder finder) =>
        find.descendant(of: find.byType(demo), matching: finder);

    await r.wait(700);
    for (final demo in [before_after.PayBefore, before_after.PayAfter]) {
      for (var i = 0; i < 3; i++) {
        await r.tap(inside(demo, find.byType(FilledButton)));
        await r.wait(330);
      }
    }
    expect(
      inside(before_after.PayBefore, find.text('Payments sent: 3')),
      findsOneWidget,
    );
    expect(
      inside(before_after.PayAfter, find.text('Payments sent: 1')),
      findsOneWidget,
    );
    await r.wait(900);

    final fields = [
      inside(before_after.SearchBefore, field),
      inside(before_after.SearchAfter, field),
    ];
    await r.type(fields, 'da');
    await r.wait(450);
    await r.type(fields, 'rt', after: 'da');
    await r.wait(2600);
    expect(
      inside(before_after.SearchBefore, find.text('Results for "da"')),
      findsOneWidget,
    );
    expect(
      inside(before_after.SearchAfter, find.text('Results for "dart"')),
      findsOneWidget,
    );
  });

  scenario('demo_throttle_antispam', (r) async {
    await r.open(const widgets.DemoApp());
    await r.wait(500);
    for (var i = 0; i < 6; i++) {
      await r.tap(find.text('Refresh'));
    }
    expect([stat('Taps'), stat('Refreshes'), stat('Blocked')], ['6', '1', '5']);
    await r.wait(1000);
    await r.tap(find.text('Refresh'));
    expect([stat('Taps'), stat('Refreshes'), stat('Blocked')], ['7', '2', '5']);
    await r.wait(1200);
  });

  scenario('demo_search_debounce', (r) async {
    await r.open(const widgets.DemoApp());
    await r.tester.tap(find.text('Search'));
    await r.tester.pumpAndSettle();
    await r.wait(500);
    await r.type([field], 'flutter');
    await r.wait(2600);
    expect(find.text('flutter result 1'), findsOneWidget);
    expect([
      stat('Keystrokes'),
      stat('API Calls'),
      stat('Saved')
    ], [
      '7',
      '1',
      '6',
    ]);
  });

  scenario('demo_async_submit', (r) async {
    await r.open(const widgets.DemoApp());
    await r.tester.tap(find.text('Async Form'));
    await r.tester.pumpAndSettle();
    await r.wait(500);
    for (var i = 0; i < 5; i++) {
      await r.tap(find.byType(FilledButton));
    }
    expect([stat('Taps'), stat('Submitted'), stat('Blocked')], ['5', '0', '4']);
    await r.wait(2600);
    expect([stat('Taps'), stat('Submitted'), stat('Blocked')], ['5', '1', '4']);
    expect(find.text('Submit Form'), findsOneWidget);
  });

  scenario('demo_concurrency_replace', (r) async {
    await r.open(const widgets.DemoApp());
    await r.tester.tap(find.text('Concurrency'));
    await r.tester.pumpAndSettle();
    await r.wait(500);
    await r.type([field], 'dart', letterTime: 260);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await r.wait(2600);
    expect(find.text('Request #4: result shown'), findsOneWidget);
    expect(find.textContaining('outdated, ignored'), findsNWidgets(3));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  scenario('demo_hooks_debounce', (r) async {
    await r.open(const hooks.HooksDemoApp());
    await r.wait(500);
    await r.type([field], 'hooks', letterTime: 200);
    await r.wait(2600);
    expect(find.text('hooks · result 1'), findsOneWidget);
    expect([stat('Keystrokes'), stat('API Calls')], ['5', '1']);
  });

  scenario('demo_riverpod_debounce', (r) async {
    await r.open(const ProviderScope(child: river.RiverpodDemoApp()));
    await r.wait(500);
    await r.type([field.first], 'riverpod');
    await r.wait(2600);
    expect(find.text('riverpod · result 1'), findsOneWidget);
    expect([stat('Keystrokes'), stat('API Calls')], ['8', '1']);
  });

  scenario('demo_riverpod_autodispose', (r) async {
    await r.open(const ProviderScope(child: river.RiverpodDemoApp()));
    await r.tester.tap(find.text('Auto-Dispose'));
    await r.tester.pumpAndSettle();
    await r.wait(500);
    await r.type([field], 'hi', letterTime: 200);
    await r.tap(find.text('Reset Provider'));
    await r.wait(1600);
    expect(find.text('Provider reset: "hi" CANCELLED'), findsOneWidget);
    expect(find.textContaining('API called'), findsNothing);
    await r.type([field], 'hey', letterTime: 200);
    await r.wait(2200);
    expect(find.text('"hey": API called'), findsOneWidget);
  });

  // Not recorded, but the rest of the apps has to work too.

  testWidgets('hooks: submit stays locked until the payment ends',
      (tester) async {
    final r = Recorder(tester, 'hooks_submit');
    await r.open(const hooks.HooksDemoApp());
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.textContaining(RegExp('Pay |Processing')).first);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect([stat('Taps'), stat('Payments'), stat('Blocked')], ['4', '1', '3']);
    await r.close();
  });

  testWidgets('riverpod: submit stays locked until the payment ends',
      (tester) async {
    final r = Recorder(tester, 'riverpod_submit');
    await r.open(const ProviderScope(child: river.RiverpodDemoApp()));
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byType(FilledButton));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect([stat('Taps'), stat('Payments'), stat('Blocked')], ['4', '1', '3']);
    await r.close();
  });

  testWidgets('all features: leaving a tab while its request runs is safe',
      (tester) async {
    final r = Recorder(tester, 'leave');
    await r.open(const all.DemoApp(), size: const Size(390, 844));
    for (final (tab, button) in [
      ('Buttons', 'Submit Form'),
      ('Advanced', 'Start Operation'),
    ]) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      await tester.tap(find.text(button));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Throttle'));
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull, reason: tab);
    }
    await r.close();
  });

  for (final (name, app, tabs) in <(String, Widget, List<String>)>[
    (
      'hooks',
      const hooks.HooksDemoApp(),
      ['Submit', 'Async', 'Live Preview', 'Search'],
    ),
    (
      'riverpod',
      const ProviderScope(child: river.RiverpodDemoApp()),
      ['Submit', 'Auto-Dispose', 'Search'],
    ),
    (
      'all features',
      const all.DemoApp(),
      ['Debounce', 'Search', 'Buttons', 'Advanced', 'Enterprise', 'Throttle'],
    ),
  ]) {
    testWidgets('$name: every tab fits on a phone', (tester) async {
      final r = Recorder(tester, 'tabs');
      await r.open(app, size: const Size(390, 844));
      for (final tab in tabs) {
        await tester.tap(find.text(tab).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull, reason: tab);
      }
      await r.close();
    });
  }
}
