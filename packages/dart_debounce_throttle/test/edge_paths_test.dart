import 'dart:async';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:dart_debounce_throttle/src/rate_limiter_stores/redis_store.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  group('ConcurrentAsyncThrottler', () {
    testVirtual('enqueue: a failing call rejects itself, not the queue',
        () async {
      final throttler = ConcurrentAsyncThrottler(mode: ConcurrencyMode.enqueue);
      final failing = throttler.call(() async => throw StateError('one'));
      final next = throttler.call(() async {});
      await expectLater(failing, throwsStateError);
      expect((await next).isExecuted, isTrue);
    });

    for (final mode in ConcurrencyMode.values) {
      testVirtual('${mode.name}: isLocked and pendingCount follow the work',
          () async {
        final throttler = ConcurrentAsyncThrottler(mode: mode);
        expect(throttler.pendingCount, 0);
        final onTap = throttler.wrap(() => Future<void>.delayed(_ms * 20))!;
        onTap();
        await Future<void>.delayed(_ms);
        expect(throttler.isLocked, isTrue);
        expect(throttler.pendingCount, 1);
        await Future<void>.delayed(_ms * 30);
        expect(throttler.isLocked, isFalse);
        expect(throttler.pendingCount, 0);
        throttler.dispose();
      });
    }

    test('wrap(null) keeps a button disabled', () {
      expect(ConcurrentAsyncThrottler().wrap(null), isNull);
    });
  });

  group('errors', () {
    test('AsyncThrottler, disabled: onError is called and error rethrown',
        () async {
      final errors = <Object>[];
      final throttler = AsyncThrottler(
        enabled: false,
        resetOnError: true,
        onError: (e, _) {
          errors.add(e);
          throw StateError('handler is broken too');
        },
      );
      await expectLater(
        throttler.call(() async => throw const FormatException()),
        throwsFormatException,
      );
      expect(errors.single, isA<FormatException>());
    });

    test('AsyncThrottler: a broken onError does not hide the error', () async {
      final throttler =
          AsyncThrottler(onError: (_, __) => throw StateError(''));
      await expectLater(
        throttler.call(() async => throw const FormatException()),
        throwsFormatException,
      );
      expect(throttler.isLocked, isFalse);
    });

    test('AsyncDebouncer, disabled: error is rethrown', () async {
      final debouncer = AsyncDebouncer(enabled: false, resetOnError: true);
      await expectLater(
        debouncer.call(() async => throw const FormatException()),
        throwsFormatException,
      );
    });

    test('BatchThrottler keeps working after a failed batch', () {
      var batches = 0;
      final batcher = BatchThrottler(
        duration: _ms * 10,
        onBatchExecute: (_) {
          batches++;
          if (batches == 1) throw StateError('first');
        },
      );
      batcher.call(() {});
      expect(batcher.flush, throwsStateError);
      batcher.call(() {});
      batcher.flush();
      expect(batches, 2);
    });

    test('CancellationException names its reason', () {
      expect(CancellationException('stop').toString(), contains('stop'));
    });
  });

  testVirtual('AsyncDebouncer drops the result of a superseded run', () async {
    final debouncer = AsyncDebouncer(duration: _ms * 10);
    final old = debouncer.callWithResult(() async {
      await Future<void>.delayed(_ms * 50);
      return 'old';
    });
    await Future<void>.delayed(_ms * 20);
    final fresh = debouncer.callWithResult(() async => 'new');
    expect((await old).isCancelled, isTrue);
    expect((await fresh).value, 'new');
    await Future<void>.delayed(_ms * 50);
  });

  group('Stream extensions', () {
    for (final (name, limit) in [
      ('debounce', (Stream<int> s) => s.debounce(_ms)),
      ('throttle', (Stream<int> s) => s.throttle(_ms)),
    ]) {
      test('$name forwards pause, resume, errors and done', () async {
        final source = StreamController<int>();
        final events = <Object>[];
        final finished = Completer<void>();
        final subscription = limit(source.stream).listen(
          events.add,
          onError: events.add,
          onDone: finished.complete,
        );
        subscription.pause();
        await Future<void>.delayed(Duration.zero);
        expect(source.isPaused, isTrue);
        subscription.resume();
        expect(source.isPaused, isFalse);

        source.addError('oops');
        source.add(1);
        await source.close();
        await finished.future;
        expect(events, ['oops', 1]);
      });
    }
  });

  group('Stores', () {
    test('clearState gives a full bucket again', () async {
      final sync = InMemoryRateLimiterStore()
        ..saveState(
          'k',
          const RateLimiterState(tokens: 3, lastRefillMicroseconds: 9),
        )
        ..clearState('k');
      expect(sync.fetchState('k').lastRefillMicroseconds, 0);

      final store = AsyncInMemoryRateLimiterStore();
      final limiter =
          DistributedRateLimiter(key: 'k', store: store, maxTokens: 1);
      expect(await limiter.tryAcquire(), isTrue);
      expect(await limiter.tryAcquire(), isFalse);
      await store.clearState('k');
      expect(await limiter.tryAcquire(), isTrue);
    });

    test('a clock that jumps back neither adds nor removes tokens', () async {
      final store = AsyncInMemoryRateLimiterStore();
      final future = DateTime.now().add(const Duration(hours: 1));
      await store.saveState(
        'k',
        RateLimiterState(
          tokens: 2,
          lastRefillMicroseconds: future.microsecondsSinceEpoch,
        ),
      );
      final limiter =
          DistributedRateLimiter(key: 'k', store: store, maxTokens: 9);
      expect(await limiter.availableTokens, 2);
    });

    test('Redis: state survives between limiters and keys are namespaced',
        () async {
      final redis = _FakeRedis();
      final store = RedisRateLimiterStore(
        redis: redis,
        keyPrefix: 'app:',
        ttl: const Duration(minutes: 1),
      );
      DistributedRateLimiter create() => DistributedRateLimiter(
            key: 'user',
            store: store,
            maxTokens: 1,
            refillInterval: const Duration(hours: 1),
          );

      expect(await create().tryAcquire(), isTrue);
      expect(await create().tryAcquire(), isFalse);
      expect(redis.ttls, {'app:user': 60});
      expect(await store.getKeyCount(), 1);
      expect(await store.isHealthy(), isTrue);

      redis.data['other'] = 'kept';
      await store.clearAll();
      expect(redis.data, {'other': 'kept'});
      await store.clearAll(); // nothing left to delete

      redis.data['app:user'] = 'garbage';
      expect((await store.fetchState('user')).lastRefillMicroseconds, 0);
    });

    test('Redis: health check and counts survive a dead server', () async {
      final errors = <Object>[];
      final store = RedisRateLimiterStore(
        redis: _FakeRedis()..isDown = true,
        onError: (e, _) => errors.add(e),
      );
      expect(await store.isHealthy(), isFalse);
      expect(await store.getKeyCount(), 0);
      await store.clearAll();
      expect(errors, hasLength(1));
    });

    test('Redis: failures reach the global logger', () async {
      addTearDown(DebounceThrottleConfig.reset);
      final messages = <String>[];
      DebounceThrottleConfig.init(
        logLevel: LogLevel.error,
        logHandler: (_, message, __, ___) => messages.add(message),
      );
      await RedisRateLimiterStore(redis: _FakeRedis()..isDown = true)
          .fetchState('k');
      expect(messages.single, contains('Redis read failed'));
    });

    test('Memcached: state survives, garbage is ignored', () async {
      final client = _FakeMemcached();
      final store = MemcachedRateLimiterStore(client: client);
      final limiter = DistributedRateLimiter(
        key: 'user',
        store: store,
        maxTokens: 1,
        refillInterval: const Duration(hours: 1),
      );
      expect(await limiter.tryAcquire(), isTrue);
      expect(await limiter.tryAcquire(), isFalse);

      client.data['ratelimit:user'] = 'garbage';
      expect((await store.fetchState('user')).lastRefillMicroseconds, 0);
      await store.clearState('user');
      expect(client.data, isEmpty);
      await expectLater(store.clearAll(), throwsUnimplementedError);
    });
  });
}

/// The part of `Command` from package:redis that the store uses.
class _FakeRedis {
  final data = <String, String>{};
  final ttls = <String, int>{};
  bool isDown = false;

  Future<dynamic> get(String key) async =>
      isDown ? throw StateError('down') : data[key];

  // ignore: non_constant_identifier_names
  Future<dynamic> send_object(List<Object?> command) async {
    if (isDown) throw StateError('down');
    final args = command.skip(1).cast<Object>().toList();
    switch (command.first) {
      case 'PING':
        return 'PONG';
      case 'SET':
        data[args[0] as String] = args[1] as String;
        ttls[args[0] as String] = args[3] as int;
        return 'OK';
      case 'KEYS':
        final prefix = (args[0] as String).replaceAll('*', '');
        return data.keys.where((k) => k.startsWith(prefix)).toList();
      case 'DEL':
        args.forEach(data.remove);
        return args.length;
    }
    throw UnsupportedError('${command.first}');
  }
}

/// The part of `Client` from package:memcache that the store uses.
class _FakeMemcached {
  final data = <String, String>{};
  Future<dynamic> get(String key) async => data[key];
  Future<void> set(String key, String value, {int? expiration}) async =>
      data[key] = value;
  Future<void> delete(String key) async => data.remove(key);
}
