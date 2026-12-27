import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

const _delay = Duration(milliseconds: 100);

void main() {
  group('CancellationToken.onCancel', () {
    test('runs once on cancel', () {
      final token = CancellationToken();
      var calls = 0;
      token.onCancel(() => calls++);
      expect(calls, 0);
      token
        ..cancel()
        ..cancel();
      expect(calls, 1);
    });

    test('runs right away when already cancelled', () {
      var calls = 0;
      (CancellationToken()..cancel()).onCancel(() => calls++);
      expect(calls, 1);
    });

    test('an error is uncaught and does not stop the other callbacks', () {
      final errors = <Object>[];
      var calls = 0;
      runZonedGuarded(() {
        CancellationToken()
          ..onCancel(() => throw StateError('boom'))
          ..onCancel(() => calls++)
          ..cancel();
      }, (error, _) => errors.add(error));
      expect(errors, [isA<StateError>()]);
      expect(calls, 1);
    });
  });

  group('AsyncDebouncer.callWithToken', () {
    // Starts a request that fails when its token is cancelled, like dio.
    Future<String> request(CancellationToken token) {
      final completer = Completer<String>();
      token.onCancel(() => completer.completeError(StateError('aborted')));
      return completer.future;
    }

    test('a newer call aborts the running one, without reporting an error', () {
      fakeAsync((async) {
        final errors = <Object>[];
        final debouncer = AsyncDebouncer(
          duration: _delay,
          onError: (error, _) => errors.add(error),
        );
        DebounceResult<String>? first;
        DebounceResult<String>? second;

        debouncer.callWithToken(request).then((r) => first = r);
        async.elapse(_delay);
        expect(debouncer.isExecuting, isTrue);

        debouncer.callWithToken((_) async => 'new').then((r) => second = r);
        async.flushMicrotasks();
        expect(first!.isCancelled, isTrue);
        expect(debouncer.isExecuting, isFalse);

        async.elapse(_delay);
        expect(second!.value, 'new');
        expect(errors, isEmpty);
      });
    });

    test('cancel and dispose cancel the token', () {
      for (final stop in [
        (AsyncDebouncer d) => d.cancel(),
        (AsyncDebouncer d) => d.dispose(),
      ]) {
        fakeAsync((async) {
          final debouncer = AsyncDebouncer(duration: _delay);
          CancellationToken? token;
          debouncer.callWithToken((t) => request(token = t));
          async.elapse(_delay);
          expect(token!.isCancelled, isFalse);
          stop(debouncer);
          expect(token!.isCancelled, isTrue);
          async.flushMicrotasks();
        });
      }
    });

    test('a finished call is not cancelled by the next one', () {
      fakeAsync((async) {
        final debouncer = AsyncDebouncer(duration: _delay);
        CancellationToken? token;
        debouncer.callWithToken((t) async => token = t);
        async.elapse(_delay);
        debouncer.callWithToken((_) async {});
        expect(token!.isCancelled, isFalse);
        async.elapse(_delay);
      });
    });

    test('an error of the current call is still reported', () {
      fakeAsync((async) {
        final errors = <Object>[];
        Object? thrown;
        final debouncer = AsyncDebouncer(
          duration: _delay,
          onError: (error, _) => errors.add(error),
        );
        debouncer
            .callWithToken<void>((_) async => throw StateError('real'))
            .then((_) {}, onError: (Object e) {
          thrown = e;
        });
        async.elapse(_delay);
        expect(errors, hasLength(1));
        expect(thrown, isA<StateError>());
      });
    });

    test('call() still reports the error of a superseded call', () {
      fakeAsync((async) {
        final errors = <Object>[];
        final request = Completer<void>();
        final debouncer = AsyncDebouncer(
          duration: _delay,
          onError: (error, _) => errors.add(error),
        );
        debouncer.call(() => request.future);
        async.elapse(_delay);
        debouncer.call(() async {});
        request.completeError(StateError('late'));
        async.elapse(_delay);
        expect(errors, hasLength(1));
      });
    });
  });
}
