// Without onError, an error must reach the zone like any other uncaught error
// (3.0.0). It used to disappear.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  Future<Never> fail() async => throw StateError('lost');

  /// Runs [act] after pumping [widget], and returns the uncaught errors.
  Future<List<Object>> uncaught(
    WidgetTester tester,
    Widget Function() build,
    void Function() act,
  ) async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      await tester.pumpWidget(MaterialApp(home: build()));
      act();
      await tester.pump(_ms * 50);
      await tester.pump(_ms * 50);
    }, (error, _) => errors.add(error));
    await tester.pumpWidget(const SizedBox());
    return errors;
  }

  late VoidCallback run;

  final builders = <String, Widget Function()>{
    'DebouncedQueryBuilder': () => DebouncedQueryBuilder<int>(
          duration: _ms * 10,
          onQuery: (_) => fail(),
          builder: (_, search, loading) {
            run = () => search!('x');
            return Text(loading ? 'busy' : 'idle');
          },
        ),
    'AsyncThrottledCallbackBuilder': () => AsyncThrottledCallbackBuilder(
          onPressed: fail,
          builder: (_, press, loading) {
            run = press!;
            return Text(loading ? 'busy' : 'idle');
          },
        ),
    'ConcurrentAsyncThrottledBuilder': () => ConcurrentAsyncThrottledBuilder(
          onPressed: fail,
          builder: (_, press, loading, __) {
            run = press!;
            return Text(loading ? 'busy' : 'idle');
          },
        ),
  };
  for (final MapEntry(key: name, value: build) in builders.entries) {
    testWidgets(name, (tester) async {
      expect(
        await uncaught(tester, build, () => run()),
        [isA<StateError>()],
      );
    });
  }

  final listeners = <String, Widget Function(Stream<int>)>{
    'StreamSafeListener': (stream) => StreamSafeListener<int>(
          stream: stream,
          onData: (_) {},
          child: const SizedBox(),
        ),
    'StreamDebounceListener': (stream) => StreamDebounceListener<int>(
          stream: stream,
          onData: (_) {},
          child: const SizedBox(),
        ),
    'StreamThrottleListener': (stream) => StreamThrottleListener<int>(
          stream: stream,
          onData: (_) {},
          child: const SizedBox(),
        ),
  };
  for (final MapEntry(key: name, value: build) in listeners.entries) {
    testWidgets(name, (tester) async {
      final source = StreamController<int>();
      final errors = await uncaught(
        tester,
        () => build(source.stream),
        () => source.addError(StateError('lost')),
      );
      expect(errors, [isA<StateError>()]);
      unawaited(source.close());
    });
  }

  testWidgets('AsyncDebouncedTextController', (tester) async {
    final loading = <bool>[];
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final controller = AsyncDebouncedTextController<int>(
        duration: _ms * 10,
        onChanged: (_) => fail(),
        onLoadingChanged: loading.add,
      );
      controller.textController.text = 'x';
      await tester.pump(_ms * 50);
      controller.dispose();
    }, (error, _) => errors.add(error));
    expect(errors, [isA<StateError>()]);
    expect(loading, [true, false]);
  });
}
