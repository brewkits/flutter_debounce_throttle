import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/virtual_time.dart';

// Shorter than the TTL used below: automatic cleanup keeps limiters that are
// still at work.
const _short = Duration(milliseconds: 10);

class TestController with EventLimiterMixin {
  void simulateSpam(int count) {
    for (var i = 0; i < count; i++) {
      debounce('dynamic_id_$i', () {
        // Simulate dynamic ID usage
      });
    }
  }
}

void main() {
  group('EventLimiterMixin Memory Guard', () {
    test('should warn when limiter count exceeds 100', () {
      final controller = TestController();

      // Enable warning-level logging so we can observe the warning.
      EventLimiterLogger.level = LogLevel.warning;
      final warnings = <String>[];
      EventLimiterLogger.handler = (level, message, name, _) {
        if (level == LogLevel.warning) warnings.add(message);
      };

      controller.simulateSpam(100);
      expect(controller.totalLimitersCount, 100);

      // 101st limiter should log a warning (no longer throws AssertionError).
      controller.debounce('trigger', () {});
      expect(warnings, isNotEmpty);
      expect(warnings.first, contains('over 100 limiter instances'));

      // Cleanup
      EventLimiterLogger.level = LogLevel.none;
      EventLimiterLogger.handler = null;
      controller.cancelAll();
    });

    test('should allow cleanup with remove() to prevent warnings', () {
      final controller = TestController();

      // Create 100 limiters (at the threshold, won't trigger warning)
      for (var i = 0; i < 100; i++) {
        controller.debounce('item_$i', () {});
      }

      // Remove 50 limiters
      for (var i = 0; i < 50; i++) {
        controller.remove('item_$i');
      }

      // Should have only 50 left, no warning on next debounce
      expect(controller.totalLimitersCount, 50);
      expect(
        () => controller.debounce('new_item', () {}),
        returnsNormally,
      );

      controller.cancelAll();
    });

    test('should track all limiter types in count', () {
      final controller = TestController();

      // Add different types of limiters
      controller.debounce('d1', () {});
      controller.throttle('t1', () {});
      controller.debounceAsync<void>('ad1', () async {});
      controller.throttleAsync('at1', () async {});

      expect(controller.totalLimitersCount, 4);

      controller.cancelAll();
    });

    test('cancelAll should clear all limiters', () {
      final controller = TestController();

      controller.simulateSpam(50);
      expect(controller.totalLimitersCount, 50);

      controller.cancelAll();
      expect(controller.totalLimitersCount, 0);
    });
  });

  group('TTL Auto-Cleanup', () {
    tearDown(() {
      DebounceThrottleConfig.reset();
    });

    testVirtual('auto-cleanup can be disabled by setting TTL to null',
        () async {
      // Explicitly disable auto-cleanup
      DebounceThrottleConfig.init(limiterAutoCleanupTTL: null);

      final controller = TestController();

      // Add 50 limiters
      for (var i = 0; i < 50; i++) {
        controller.debounce('item_$i', () {});
      }

      // Wait a bit (simulating that these are "old")
      await Future.delayed(const Duration(milliseconds: 50));

      // Add another limiter - TTL is null so no auto-cleanup should occur
      controller.debounce('new_item', () {});

      // All limiters should still be there (no auto-cleanup when TTL is null)
      expect(controller.totalLimitersCount, 51);

      controller.cancelAll();
    });

    test('auto-cleanup is enabled by default with 10-minute TTL', () async {
      final config = DebounceThrottleConfig.config;

      // Verify default TTL is 10 minutes
      expect(config.limiterAutoCleanupTTL, isNotNull);
      expect(config.limiterAutoCleanupTTL, const Duration(minutes: 10));
      expect(config.limiterAutoCleanupThreshold, 100);
    });

    test('default auto-cleanup behavior (simulated with shorter TTL)',
        () async {
      DebounceThrottleConfig.init(
        limiterAutoCleanupTTL: const Duration(milliseconds: 100),
        limiterAutoCleanupThreshold: 50,
      );

      final controller = TestController();

      for (var i = 0; i < 60; i++) {
        controller.debounce('item_$i', () {}, duration: _short);
      }

      expect(controller.totalLimitersCount, 60);

      // Wait for TTL to expire, then manually trigger cleanup.
      // (Auto-cleanup now runs on a background timer, not on every call.)
      await Future.delayed(const Duration(milliseconds: 150));
      controller.triggerAutoCleanup();

      expect(controller.totalLimitersCount, 0);

      controller.cancelAll();
    });

    test('auto-cleanup removes limiters older than TTL', () async {
      DebounceThrottleConfig.init(
        limiterAutoCleanupTTL: const Duration(milliseconds: 100),
        limiterAutoCleanupThreshold: 50,
      );

      final controller = TestController();

      for (var i = 0; i < 60; i++) {
        controller.debounce('item_$i', () {}, duration: _short);
      }

      expect(controller.totalLimitersCount, 60);

      await Future.delayed(const Duration(milliseconds: 150));
      controller.triggerAutoCleanup();

      expect(controller.totalLimitersCount, 0);

      controller.cancelAll();
    });

    test('auto-cleanup preserves recently-used limiters', () async {
      DebounceThrottleConfig.init(
        limiterAutoCleanupTTL: const Duration(milliseconds: 100),
        limiterAutoCleanupThreshold: 50,
      );

      final controller = TestController();

      for (var i = 0; i < 60; i++) {
        controller.debounce('item_$i', () {}, duration: _short);
      }

      // Wait a bit, then refresh 10 limiters.
      await Future.delayed(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        controller.debounce('item_$i', () {}, duration: _short);
      }

      // Wait for the original TTL to expire (refreshed ones are still valid).
      await Future.delayed(const Duration(milliseconds: 60));
      controller.triggerAutoCleanup();

      // 10 recently-used limiters should survive.
      expect(controller.totalLimitersCount, 10);

      controller.cancelAll();
    });

    testVirtual('auto-cleanup only triggers when threshold is exceeded',
        () async {
      DebounceThrottleConfig.init(
        limiterAutoCleanupTTL: const Duration(milliseconds: 100),
        limiterAutoCleanupThreshold: 100,
      );

      final controller = TestController();

      // 50 limiters — below threshold of 100.
      for (var i = 0; i < 50; i++) {
        controller.debounce('item_$i', () {}, duration: _short);
      }

      await Future.delayed(const Duration(milliseconds: 150));
      controller.triggerAutoCleanup(); // should be a no-op below threshold

      expect(controller.totalLimitersCount, 50);

      controller.cancelAll();
    });

    test('auto-cleanup works with all limiter types', () async {
      DebounceThrottleConfig.init(
        limiterAutoCleanupTTL: const Duration(milliseconds: 100),
        limiterAutoCleanupThreshold: 20,
      );

      final controller = TestController();

      for (var i = 0; i < 10; i++) {
        controller.debounce('debounce_$i', () {}, duration: _short);
        controller.throttle('throttle_$i', () {}, duration: _short);
        controller.debounceAsync<void>('async_debounce_$i', () async {},
            duration: _short);
        controller.throttleAsync('async_throttle_$i', () async {});
      }

      expect(controller.totalLimitersCount, 40);

      await Future.delayed(const Duration(milliseconds: 150));
      controller.triggerAutoCleanup();

      expect(controller.totalLimitersCount, 0);

      controller.cancelAll();
    });
  });

  group('Manual Cleanup Methods', () {
    testVirtual('cleanupInactive() removes only inactive limiters', () async {
      final controller = TestController();

      // Add some limiters
      for (var i = 0; i < 5; i++) {
        controller.debounce('item_$i', () {});
      }

      expect(controller.totalLimitersCount, 5);

      // Wait for all to become inactive
      await Future.delayed(const Duration(milliseconds: 400));

      // Cleanup inactive
      final removed = controller.cleanupInactive();

      expect(removed, 5);
      expect(controller.totalLimitersCount, 0);
    });

    test('cleanupInactive() preserves pending limiters', () async {
      final controller = TestController();

      // Add limiters
      controller.debounce('pending1', () {});
      controller.debounce('pending2', () {});
      controller.debounce('pending3', () {});

      // These are still pending (debounce not executed yet)
      expect(controller.totalLimitersCount, 3);

      // Cleanup should not remove pending limiters
      final removed = controller.cleanupInactive();

      expect(removed, 0);
      expect(controller.totalLimitersCount, 3);

      controller.cancelAll();
    });

    test('cleanupUnused() respects inactivity period', () async {
      final controller = TestController();

      // Add limiters
      for (var i = 0; i < 10; i++) {
        controller.debounce('item_$i', () {});
      }

      expect(controller.totalLimitersCount, 10);

      // Wait 50ms
      await Future.delayed(const Duration(milliseconds: 50));

      // Use some limiters again
      for (var i = 0; i < 5; i++) {
        controller.debounce('item_$i', () {});
      }

      // Wait another 60ms
      await Future.delayed(const Duration(milliseconds: 60));

      // Cleanup limiters unused for 100ms
      // The first 5 are now 110ms old, the refreshed 5 are only 60ms old
      final removed =
          controller.cleanupUnused(const Duration(milliseconds: 100));

      expect(removed, 5);
      expect(controller.totalLimitersCount, 5);

      controller.cancelAll();
    });

    test('cleanupUnused() returns correct count', () async {
      final controller = TestController();

      // Add limiters
      for (var i = 0; i < 20; i++) {
        controller.debounce('item_$i', () {});
      }

      // Wait for all to age
      await Future.delayed(const Duration(milliseconds: 150));

      // Cleanup all older than 100ms
      final removed =
          controller.cleanupUnused(const Duration(milliseconds: 100));

      expect(removed, 20);
      expect(controller.totalLimitersCount, 0);
    });

    test('remove() forgets only that ID', () {
      final controller = TestController();

      controller.debounce('item1', () {});
      controller.throttle('item2', () {});

      expect(controller.totalLimitersCount, 2);

      controller.remove('item1');

      expect(controller.totalLimitersCount, 1);

      controller.cancelAll();
    });

    test('cancelAll() forgets every ID', () {
      final controller = TestController();

      for (var i = 0; i < 10; i++) {
        controller.debounce('item_$i', () {});
      }

      expect(controller.totalLimitersCount, 10);

      controller.cancelAll();

      expect(controller.totalLimitersCount, 0);
    });
  });
}
