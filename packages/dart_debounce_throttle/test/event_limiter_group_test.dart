import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  tearDown(DebounceThrottleConfig.reset);

  test('limits each ID on its own, and each kind on its own', () {
    fakeAsync((async) {
      final group = EventLimiterGroup();
      final log = <String>[];
      group.throttle('a', () => log.add('throttle a'));
      group.throttle('a', () => log.add('blocked'));
      group.throttle('b', () => log.add('throttle b'));
      group.debounce('a', () => log.add('replaced'), duration: _ms * 10);
      group.debounce('a', () => log.add('debounce a'), duration: _ms * 10);
      async.elapse(_ms * 10);
      expect(log, ['throttle a', 'throttle b', 'debounce a']);
      expect((group.totalCount, group.activeCount), (3, 2));
      expect(group.isActive('b'), isTrue);
      group.dispose();
    });
  });

  test('async calls report their outcome', () {
    fakeAsync((async) {
      final group = EventLimiterGroup();
      final log = <String>[];
      group.debounceAsync('a', () async => 1).then((r) => log.add('$r'));
      group.debounceAsync('a', () async => 2).then((r) => log.add('$r'));
      group
          .throttleAsync('a', () => Future<void>.delayed(_ms))
          .then((r) => log.add('$r'));
      group.throttleAsync('a', () async {}).then((r) => log.add('$r'));
      async.elapse(const Duration(seconds: 1));
      expect(
        log,
        unorderedEquals([
          'DebounceResult.cancelled',
          'DebounceResult.success(2)',
          'ThrottlerResult.executed',
          'ThrottlerResult.dropped',
        ]),
      );
      group.dispose();
    });
  });

  test('cancel keeps the limiter, remove forgets it', () {
    fakeAsync((async) {
      final group = EventLimiterGroup();
      var runs = 0;
      group.debounce('a', () => runs++);
      group.cancel('a');
      expect((group.totalCount, group.isActive('a')), (1, false));
      group.debounce('a', () => runs++);
      group.remove('a');
      expect(group.totalCount, 0);
      async.elapse(const Duration(seconds: 1));
      expect(runs, 0);
    });
  });

  test('works again after cancelAll, but not after dispose', () {
    fakeAsync((async) {
      final group = EventLimiterGroup();
      var runs = 0;
      group.cancelAll();
      group.throttle('a', () => runs++);
      expect((runs, group.isDisposed), (1, false));

      group.dispose();
      final log = <String>[];
      group.throttle('b', () => runs++);
      group.debounce('b', () => runs++);
      group.debounceAsync('b', () async => runs++).then((r) => log.add('$r'));
      group.throttleAsync('b', () async => runs++).then((r) => log.add('$r'));
      async.elapse(const Duration(seconds: 1));
      expect((runs, group.isDisposed, group.totalCount), (1, true, 0));
      expect(log, ['DebounceResult.cancelled', 'ThrottlerResult.dropped']);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('automatic cleanup never removes a limiter that is still at work',
      () async {
    DebounceThrottleConfig.init(
      limiterAutoCleanupTTL: Duration.zero,
      limiterAutoCleanupThreshold: 1,
    );
    final group = EventLimiterGroup();
    final gate = Completer<void>();
    final running = group.throttleAsync('busy', () => gate.future);
    group.debounce('idle', () {});
    group.cancel('idle');
    await Future<void>.delayed(_ms * 5);

    group.autoCleanup();
    expect((group.totalCount, group.isActive('busy')), (1, true));
    expect((await group.throttleAsync('busy', () async {})).isDropped, isTrue);
    gate.complete();
    expect((await running).isExecuted, isTrue);
    group.dispose();
  });

  test('the cleanup timer runs only above the threshold', () {
    fakeAsync((async) {
      DebounceThrottleConfig.init(limiterAutoCleanupThreshold: 2);
      final group = EventLimiterGroup();
      for (final id in ['a', 'b']) {
        group.debounce(id, () {});
      }
      expect(async.periodicTimerCount, 0);
      group.debounce('c', () {});
      expect(async.periodicTimerCount, 1);
      group.remove('c');
      async.elapse(const Duration(minutes: 1));
      expect(async.periodicTimerCount, 0);
    });
  });
}
