import 'package:example/web_demo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The demo has to show both bugs, not just claim them.
void main() {
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const WebDemoApp());
  }

  Finder inside(Type demo, Finder finder) =>
      find.descendant(of: find.byType(demo), matching: finder);

  testWidgets('three taps: three payments before, one after', (tester) async {
    await open(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(inside(PayBefore, find.byType(FilledButton)));
      await tester.tap(inside(PayAfter, find.byType(FilledButton)));
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(inside(PayBefore, find.text('Payments sent: 3')), findsOneWidget);
    expect(inside(PayAfter, find.text('Payments sent: 1')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(inside(PayAfter, find.text('Pay')), findsOneWidget);
  });

  testWidgets('the outdated answer wins before, but not after', (tester) async {
    await open(tester);
    for (final demo in [SearchBefore, SearchAfter]) {
      final field = inside(demo, find.byType(TextField));
      await tester.enterText(field, 'da');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(field, 'dart');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
    }
    expect(inside(SearchBefore, find.text('Results for "da"')), findsOneWidget);
    expect(
      inside(SearchAfter, find.text('Results for "dart"')),
      findsOneWidget,
    );
  });
}
