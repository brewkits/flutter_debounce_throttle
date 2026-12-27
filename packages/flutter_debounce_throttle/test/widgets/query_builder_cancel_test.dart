import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

const _delay = Duration(milliseconds: 100);

void main() {
  final requests = <String, Completer<String>>{};
  final aborted = <String>[];
  final results = <String>[];
  final errors = <Object>[];
  var cleared = 0;
  late bool loading;

  setUp(() {
    requests.clear();
    aborted.clear();
    results.clear();
    errors.clear();
    cleared = 0;
  });

  Widget app({bool withOnClear = true}) => MaterialApp(
        home: Scaffold(
          body: DebouncedQueryBuilder<String>.withToken(
            duration: _delay,
            onQuery: (text, token) {
              final request = requests[text] = Completer<String>();
              token.onCancel(() {
                aborted.add(text);
                request.completeError(StateError('aborted'));
              });
              return request.future;
            },
            onResult: results.add,
            onError: (error, _) => errors.add(error),
            onClear: withOnClear ? () => cleared++ : null,
            builder: (context, search, isLoading) {
              loading = isLoading;
              return TextField(onChanged: search);
            },
          ),
        ),
      );

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  testWidgets('a newer query aborts the running one', (tester) async {
    await tester.pumpWidget(app());
    await type(tester, 'da');
    await tester.pump(_delay);
    await type(tester, 'dart');
    expect(aborted, ['da']);
    expect(loading, isTrue);

    await tester.pump(_delay);
    requests['dart']!.complete('dart results');
    await tester.pump(); // Delivers the answer, which calls setState.
    await tester.pump(); // Builds with the new state.
    expect(results, ['dart results']);
    expect(errors, isEmpty);
    expect(loading, isFalse);
  });

  testWidgets('clearing aborts the running query at once', (tester) async {
    await tester.pumpWidget(app());
    await type(tester, 'da');
    await tester.pump(_delay);
    await type(tester, '');
    expect(cleared, 1);
    expect(aborted, ['da']);
    expect(loading, isFalse);

    await tester.pump(_delay);
    expect(requests.keys, ['da']);
    expect(results, isEmpty);
    expect(errors, isEmpty);
  });

  testWidgets('clearing drops a query that is still waiting', (tester) async {
    await tester.pumpWidget(app());
    await type(tester, 'da');
    await type(tester, '');
    await tester.pump(_delay);
    expect(cleared, 1);
    expect(requests, isEmpty);
    expect(loading, isFalse);
  });

  testWidgets('without onClear an empty text is a query', (tester) async {
    await tester.pumpWidget(app(withOnClear: false));
    await type(tester, 'da');
    await type(tester, '');
    await tester.pump(_delay);
    expect(requests.keys, ['']);
    requests['']!.complete('all');
    await tester.pump();
    expect(results, ['all']);
  });

  testWidgets('removing the widget aborts the query', (tester) async {
    await tester.pumpWidget(app());
    await type(tester, 'da');
    await tester.pump(_delay);
    await tester.pumpWidget(const SizedBox());
    expect(aborted, ['da']);
    expect(errors, isEmpty);
  });

  testWidgets('a null onQuery disables the search', (tester) async {
    void Function(String)? callback = (_) {};
    await tester.pumpWidget(DebouncedQueryBuilder<String>.withToken(
      onQuery: null,
      builder: (context, search, isLoading) {
        callback = search;
        return const SizedBox();
      },
    ));
    expect(callback, isNull);
  });
}
