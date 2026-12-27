import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:test/test.dart';

void main() {
  tearDown(DebounceThrottleConfig.reset);

  group('Logger', () {
    test('only passes messages at or below the configured level', () {
      final seen = <LogLevel>[];
      EventLimiterLogger.handler = (level, _, __, ___) => seen.add(level);
      addTearDown(() => EventLimiterLogger.handler = null);

      void logAll() {
        EventLimiterLogger.debug('d');
        EventLimiterLogger.info('i');
        EventLimiterLogger.warning('w');
        EventLimiterLogger.error('e');
      }

      EventLimiterLogger.level = LogLevel.none;
      logAll();
      expect(seen, isEmpty);

      EventLimiterLogger.level = LogLevel.warning;
      logAll();
      expect(seen, [LogLevel.warning, LogLevel.error]);

      seen.clear();
      EventLimiterLogger.level = LogLevel.debug;
      logAll();
      expect(seen, hasLength(4));
    });

    test('prints level, name and message without a handler', () {
      final lines = <String>[];
      runZoned(
        () {
          EventLimiterLogger.level = LogLevel.info;
          EventLimiterLogger.info('hello', name: 'search');
          EventLimiterLogger.info('anonymous');
        },
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, line) => lines.add(line),
        ),
      );
      expect(lines.first, startsWith('[INFO] [search] hello at '));
      expect(lines.last, startsWith('[INFO] anonymous at '));
    });

    test('limiters log through it, using their own name', () {
      final seen = <(LogLevel, String?)>[];
      DebounceThrottleConfig.init(
        logLevel: LogLevel.debug,
        // debugLog() of a limiter in debugMode uses the same handler.
        logHandler: (level, _, name, __) => seen.add((level, name)),
      );
      final limiter = Throttler(name: 'pay', debugMode: true)
        ..debugLog('d')
        ..infoLog('i')
        ..warnLog('w')
        ..errorLog('e');
      addTearDown(limiter.dispose);
      expect(seen, [
        (LogLevel.debug, 'pay'),
        (LogLevel.info, 'pay'),
        (LogLevel.warning, 'pay'),
        (LogLevel.error, 'pay'),
      ]);
    });
  });

  test('config values reach the limiters', () {
    const s = Duration(seconds: 1);
    DebounceThrottleConfig.init(
      defaultDebounceDuration: s * 2,
      defaultThrottleDuration: s * 3,
      defaultAsyncTimeout: s * 4,
      limiterAutoCleanupThreshold: 7,
    );
    expect(Debouncer().duration, s * 2);
    expect(AsyncDebouncer().duration, s * 2);
    expect(Throttler().duration, s * 3);
    expect(AsyncThrottler().maxDuration, s * 4);
    expect(DebounceThrottleConfig.config.limiterAutoCleanupThreshold, 7);
  });

  test('ConcurrencyMode describes itself', () {
    expect(
      ConcurrencyMode.values.map((m) => m.displayName),
      ['Drop', 'Enqueue', 'Replace', 'Keep Latest'],
    );
    expect(ConcurrencyMode.values.map((m) => m.description).toSet(),
        hasLength(ConcurrencyMode.values.length));
    expect(ConcurrencyMode.values.where((m) => m.requiresQueue),
        [ConcurrencyMode.enqueue]);
    expect(ConcurrencyMode.values.where((m) => m.supportsPending),
        [ConcurrencyMode.enqueue, ConcurrencyMode.keepLatest]);
  });
}
