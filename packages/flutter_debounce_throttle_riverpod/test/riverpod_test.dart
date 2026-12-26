import 'dart:async';

import 'package:flutter_debounce_throttle_riverpod/flutter_debounce_throttle_riverpod.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

// ─── Test provider ────────────────────────────────────────────────────────────

/// A real provider whose [ref] is exposed and whose lifecycle the test controls.
///
/// `Ref` is sealed in Riverpod 3, so it cannot be faked.
class _TestProvider {
  _TestProvider() {
    _container.read(Provider<void>((ref) => this.ref = ref));
  }

  final _container = ProviderContainer();
  late final Ref ref;

  void dispose() => _container.dispose();
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

EventLimiterController _controller(_TestProvider provider) =>
    EventLimiterController(provider.ref);

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  // ─── Constructor & Lifecycle ─────────────────────────────────────────────

  group('EventLimiterController — lifecycle', () {
    test('is disposed together with the provider', () {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      ctrl.throttle('x', () {});
      expect(ctrl.isActive('x'), isTrue);

      provider.dispose();

      expect(ctrl.isActive('x'), isFalse);
      ctrl.throttle('x', () => fail('must not run after dispose'));
    });

    test('standalone() does not register ref.onDispose', () {
      final ctrl = EventLimiterController.standalone();
      // No exception — no ref involved
      expect(() => ctrl.debounce('x', () {}), returnsNormally);
      ctrl.dispose();
    });

    test('ref.eventLimiter() extension creates controller', () {
      final provider = _TestProvider();
      final ctrl = provider.ref.eventLimiter();
      expect(ctrl, isA<EventLimiterController>());
    });

    testVirtual('cancelAll is called when provider is disposed', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var fired = false;

      ctrl.debounce('x', () => fired = true,
          duration: const Duration(milliseconds: 200));

      provider.dispose(); // triggers cancelAll via onDispose

      await Future.delayed(const Duration(milliseconds: 300));
      expect(fired, false); // debounce was cancelled
    });

    test('dispose() is idempotent', () {
      final ctrl = EventLimiterController.standalone();
      expect(() {
        ctrl.dispose();
        ctrl.dispose();
        ctrl.dispose();
      }, returnsNormally);
    });

    testVirtual('calls after dispose are silently dropped', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      provider.dispose();

      var fired = false;
      ctrl.debounce('x', () => fired = true);
      ctrl.throttle('y', () => fired = true);
      await ctrl.debounceAsync('z', () async => fired = true);

      await Future.delayed(const Duration(milliseconds: 100));
      expect(fired, false);
    });

    test('multiple providers each get independent controllers', () {
      final provider1 = _TestProvider();
      final provider2 = _TestProvider();

      final ctrl1 = _controller(provider1);
      final ctrl2 = _controller(provider2);

      expect(identical(ctrl1, ctrl2), false);

      provider1.dispose();
      // ctrl2 still usable
      expect(() => ctrl2.debounce('x', () {}), returnsNormally);
      provider2.dispose();
    });
  });

  // ─── Debounce ────────────────────────────────────────────────────────────

  group('EventLimiterController — debounce', () {
    testVirtual('executes action after duration', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      ctrl.debounce('x', () => count++,
          duration: const Duration(milliseconds: 60));
      expect(count, 0);

      await Future.delayed(const Duration(milliseconds: 120));
      expect(count, 1);
      provider.dispose();
    });

    testVirtual('100 rapid calls collapse to 1 execution', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      for (var i = 0; i < 100; i++) {
        ctrl.debounce('search', () => count++,
            duration: const Duration(milliseconds: 60));
      }

      await Future.delayed(const Duration(milliseconds: 120));
      expect(count, 1);
      provider.dispose();
    });

    testVirtual('last value wins', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var last = 0;

      for (var i = 1; i <= 10; i++) {
        final v = i;
        ctrl.debounce('x', () => last = v,
            duration: const Duration(milliseconds: 60));
      }

      await Future.delayed(const Duration(milliseconds: 120));
      expect(last, 10);
      provider.dispose();
    });

    testVirtual('different IDs are independent', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      final log = <String>[];

      ctrl.debounce('a', () => log.add('a'),
          duration: const Duration(milliseconds: 60));
      ctrl.debounce('b', () => log.add('b'),
          duration: const Duration(milliseconds: 60));

      await Future.delayed(const Duration(milliseconds: 120));
      expect(log, containsAll(['a', 'b']));
      provider.dispose();
    });

    testVirtual('cancel(id) prevents specific debounce from firing', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var fired = false;

      ctrl.debounce('x', () => fired = true,
          duration: const Duration(milliseconds: 80));
      ctrl.cancel('x');

      await Future.delayed(const Duration(milliseconds: 150));
      expect(fired, false);
      provider.dispose();
    });

    testVirtual('cancelAll() stops all pending debounces', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      for (var i = 0; i < 5; i++) {
        ctrl.debounce('k$i', () => count++,
            duration: const Duration(milliseconds: 80));
      }

      ctrl.cancelAll();

      await Future.delayed(const Duration(milliseconds: 150));
      expect(count, 0);
      provider.dispose();
    });

    testVirtual('reuse same ID: timer resets correctly', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      ctrl.debounce('x', () => count++,
          duration: const Duration(milliseconds: 60));
      await Future.delayed(const Duration(milliseconds: 30));
      ctrl.debounce('x', () => count++,
          duration: const Duration(milliseconds: 60));

      await Future.delayed(const Duration(milliseconds: 120));
      expect(count, 1);
      provider.dispose();
    });

    testVirtual('sequential debounces (with gap) each execute once', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      ctrl.debounce('x', () => count++,
          duration: const Duration(milliseconds: 50));
      await Future.delayed(const Duration(milliseconds: 100));

      ctrl.debounce('x', () => count++,
          duration: const Duration(milliseconds: 50));
      await Future.delayed(const Duration(milliseconds: 100));

      expect(count, 2);
      provider.dispose();
    });
  });

  // ─── Throttle ────────────────────────────────────────────────────────────

  group('EventLimiterController — throttle', () {
    test('first call executes immediately', () {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 100));
      expect(count, 1);
      provider.dispose();
    });

    test('subsequent calls within duration are dropped', () {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      for (var i = 0; i < 10; i++) {
        ctrl.throttle('x', () => count++,
            duration: const Duration(milliseconds: 200));
      }

      expect(count, 1);
      provider.dispose();
    });

    testVirtual('allows execution after cooldown', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 50));
      await Future.delayed(const Duration(milliseconds: 100));
      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 50));

      expect(count, 2);
      provider.dispose();
    });

    test('different IDs throttle independently', () {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var aCount = 0;
      var bCount = 0;

      for (var i = 0; i < 5; i++) {
        ctrl.throttle('a', () => aCount++,
            duration: const Duration(milliseconds: 200));
        ctrl.throttle('b', () => bCount++,
            duration: const Duration(milliseconds: 200));
      }

      expect(aCount, 1);
      expect(bCount, 1);
      provider.dispose();
    });

    test('cancel(id) stops throttle lock — next call executes', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 200));
      ctrl.cancel('x'); // remove lock

      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 200));
      expect(count, 2);
      provider.dispose();
    });

    test('isActive returns true while locked', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      ctrl.throttle('x', () {}, duration: const Duration(milliseconds: 200));
      expect(ctrl.isActive('x'), true);

      provider.dispose();
    });
  });

  // ─── Async Debounce ───────────────────────────────────────────────────────

  group('EventLimiterController — debounceAsync', () {
    test('resolves with value after duration', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      final result = await ctrl.debounceAsync(
        'fetch',
        () async => 'data',
        duration: const Duration(milliseconds: 50),
      );

      expect(result.value, 'data');
      provider.dispose();
    });

    test('rapid calls: only last resolves with value, rest are cancelled',
        () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      final futures = <Future<DebounceResult<String>>>[];
      for (var i = 0; i < 5; i++) {
        final v = 'result$i';
        futures.add(ctrl.debounceAsync('fetch', () async => v,
            duration: const Duration(milliseconds: 60)));
      }

      final results = await Future.wait(futures);
      final values = results.where((r) => r.isSuccess).map((r) => r.value);
      expect(values, ['result4']);
      provider.dispose();
    });

    test('debounceAsync distinguishes null value from cancellation', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      final f1 = ctrl.debounceAsync<String?>(
        'search',
        () async => null, // legitimate null
        duration: const Duration(milliseconds: 60),
      );
      final f2 = ctrl.debounceAsync<String?>(
        'search',
        () async => 'data',
        duration: const Duration(milliseconds: 60),
      );

      final r1 = await f1;
      final r2 = await f2;

      expect(r1.isCancelled, true);
      expect(r2.isSuccess, true);
      expect(r2.value, 'data');
      provider.dispose();
    });

    test('debounceAsyncResult still works as an alias', () async {
      final ctrl = EventLimiterController.standalone();
      // ignore: deprecated_member_use_from_same_package
      final result = await ctrl.debounceAsyncResult(
        'fetch',
        () async => 1,
        duration: const Duration(milliseconds: 1),
      );
      expect(result.value, 1);
      ctrl.dispose();
    });

    test('cancelAll cancels, but keeps the controller usable', () async {
      final ctrl = EventLimiterController.standalone();
      final cancelled = ctrl.debounceAsync('fetch', () async => 1);
      ctrl.cancelAll();
      expect((await cancelled).isCancelled, true);
      final next = await ctrl.debounceAsync(
        'fetch',
        () async => 2,
        duration: const Duration(milliseconds: 1),
      );
      expect(next.value, 2);
      ctrl.dispose();
    });

    test('debounceAsync result.when() maps to correct branch', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      final log = <String>[];

      final result = await ctrl.debounceAsync<List<String>>(
        'search',
        () async => ['item1', 'item2'],
        duration: const Duration(milliseconds: 50),
      );

      result.when(
        onSuccess: (data) => log.add('loaded:${data.length}'),
        onCancelled: () => log.add('cancelled'),
      );

      expect(log, ['loaded:2']);
      provider.dispose();
    });

    test('cancellation from provider dispose resolves as cancelled', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      final future = ctrl.debounceAsync<String>(
        'fetch',
        () async => 'data',
        duration: const Duration(milliseconds: 300),
      );

      provider.dispose(); // cancels pending debounce

      final result = await future;
      expect(result.isCancelled, isTrue);
    });

    test('cancel(id) resolves the future as cancelled', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      final future = ctrl.debounceAsync<String>(
        'fetch',
        () async => 'data',
        duration: const Duration(milliseconds: 200),
      );

      ctrl.cancel('fetch');
      final result = await future;
      expect(result.isCancelled, isTrue);
    });
  });

  // ─── Async Throttle ───────────────────────────────────────────────────────

  group('EventLimiterController — throttleAsync', () {
    test('reports executed and dropped calls', () async {
      final ctrl = EventLimiterController.standalone();
      final gate = Completer<void>();
      final first = ctrl.throttleAsync('save', () => gate.future);
      expect((await ctrl.throttleAsync('save', () async {})).isDropped, true);
      gate.complete();
      expect((await first).isExecuted, true);

      ctrl.dispose();
      expect((await ctrl.throttleAsync('save', () async {})).isDropped, true);
    });

    testVirtual('first call executes, concurrent calls are ignored', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      // Fire and forget first (slow)
      unawaited(ctrl.throttleAsync(
        'upload',
        () async {
          await Future.delayed(const Duration(milliseconds: 100));
          count++;
        },
      ));

      // These are ignored while first is running
      for (var i = 0; i < 5; i++) {
        unawaited(ctrl.throttleAsync('upload', () async => count++));
      }

      await Future.delayed(const Duration(milliseconds: 200));
      expect(count, 1);
      provider.dispose();
    });

    testVirtual('executes after previous completes', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var count = 0;

      await ctrl.throttleAsync(
        'x',
        () async {
          await Future.delayed(const Duration(milliseconds: 30));
          count++;
        },
        maxDuration: const Duration(seconds: 5),
      );

      await ctrl.throttleAsync(
        'x',
        () async => count++,
        maxDuration: const Duration(seconds: 5),
      );

      expect(count, 2);
      provider.dispose();
    });
  });

  // ─── isActive ─────────────────────────────────────────────────────────────

  group('EventLimiterController — isActive', () {
    test('isActive false for unknown key', () {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      expect(ctrl.isActive('unknown'), false);
      provider.dispose();
    });

    test('isActive true while debounce pending', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      ctrl.debounce('x', () {}, duration: const Duration(milliseconds: 200));
      expect(ctrl.isActive('x'), true);

      provider.dispose();
    });

    test('isActive false after cancel', () {
      final provider = _TestProvider();
      final ctrl = _controller(provider);

      ctrl.debounce('x', () {}, duration: const Duration(milliseconds: 200));
      ctrl.cancel('x');

      expect(ctrl.isActive('x'), false);
      provider.dispose();
    });
  });

  // ─── Real-World: Search Notifier Simulation ───────────────────────────────

  group('Real-world: search notifier simulation', () {
    testVirtual('debounced search: only last query reaches API', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      final apiHits = <String>[];

      Future<void> onSearch(String query) async {
        await ctrl.debounceAsync<List<String>>(
          'search',
          () async {
            apiHits.add(query);
            return ['result:$query'];
          },
          duration: const Duration(milliseconds: 60),
        );
      }

      unawaited(onSearch('a'));
      await Future.delayed(const Duration(milliseconds: 20));
      unawaited(onSearch('ab'));
      await Future.delayed(const Duration(milliseconds: 20));
      unawaited(onSearch('abc'));

      await Future.delayed(const Duration(milliseconds: 150));

      expect(apiHits, ['abc']); // Only the last query hit the API
      provider.dispose();
    });

    testVirtual('throttled save: rapid saves produce 1 API call', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var saveCount = 0;

      for (var i = 0; i < 10; i++) {
        ctrl.throttle('save', () => saveCount++,
            duration: const Duration(milliseconds: 200));
        await Future.delayed(const Duration(milliseconds: 10));
      }

      expect(saveCount, 1);
      provider.dispose();
    });

    testVirtual('provider dispose cancels in-flight debounce', () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var stateUpdated = false;

      unawaited(ctrl.debounceAsync<String>(
        'search',
        () async {
          await Future.delayed(const Duration(milliseconds: 100));
          return 'result';
        },
        duration: const Duration(milliseconds: 50),
      ).then((result) {
        if (result.isSuccess) stateUpdated = true;
      }));

      await Future.delayed(const Duration(milliseconds: 60));
      provider.dispose(); // Provider invalidated

      await Future.delayed(const Duration(milliseconds: 200));
      expect(stateUpdated, false); // State not updated after dispose
    });

    testVirtual(
        'DebounceResult.when() enables clean BLoC/Notifier emit pattern',
        () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      final states = <String>[];

      Future<void> onQuery(String query) async {
        final result = await ctrl.debounceAsync<List<String>>(
          'query',
          () async => ['item:$query'],
          duration: const Duration(milliseconds: 40),
        );
        result.when(
          onSuccess: (data) => states.add('Loaded(${data.length})'),
          onCancelled: () => states.add('Idle'),
        );
      }

      // Rapid burst → only last completes as success
      unawaited(onQuery('a'));
      await Future.delayed(const Duration(milliseconds: 15));
      unawaited(onQuery('ab'));
      await Future.delayed(const Duration(milliseconds: 15));
      unawaited(onQuery('abc'));

      await Future.delayed(const Duration(milliseconds: 150));

      final loaded = states.where((s) => s.startsWith('Loaded'));
      expect(loaded.length, 1);
      expect(loaded.first, 'Loaded(1)');
      provider.dispose();
    });

    testVirtual('multiple operations on same controller are independent',
        () async {
      final provider = _TestProvider();
      final ctrl = _controller(provider);
      var searchCount = 0;
      var saveCount = 0;

      // Debounce search: rapid calls collapse
      for (var i = 0; i < 5; i++) {
        ctrl.debounce('search', () => searchCount++,
            duration: const Duration(milliseconds: 60));
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Throttle save: fires once
      for (var i = 0; i < 5; i++) {
        ctrl.throttle('save', () => saveCount++,
            duration: const Duration(milliseconds: 100));
      }

      await Future.delayed(const Duration(milliseconds: 150));

      expect(searchCount, 1);
      expect(saveCount, 1);
      provider.dispose();
    });
  });

  // ─── Standalone Usage ─────────────────────────────────────────────────────

  group('EventLimiterController.standalone', () {
    testVirtual('debounce works without ref', () async {
      final ctrl = EventLimiterController.standalone();
      var count = 0;

      ctrl.debounce('x', () => count++,
          duration: const Duration(milliseconds: 50));
      await Future.delayed(const Duration(milliseconds: 100));

      expect(count, 1);
      ctrl.dispose();
    });

    testVirtual('dispose cancels pending timers', () async {
      final ctrl = EventLimiterController.standalone();
      var fired = false;

      ctrl.debounce('x', () => fired = true,
          duration: const Duration(milliseconds: 100));
      ctrl.dispose();

      await Future.delayed(const Duration(milliseconds: 200));
      expect(fired, false);
    });

    test('throttle works without ref', () {
      final ctrl = EventLimiterController.standalone();
      var count = 0;

      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 100));
      ctrl.throttle('x', () => count++,
          duration: const Duration(milliseconds: 100));

      expect(count, 1);
      ctrl.dispose();
    });
  });
}
