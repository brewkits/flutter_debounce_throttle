// Runs against a real Redis server, because the point of this package is what
// happens inside Redis:
//
//   docker run --rm -p 6379:6379 redis
//   REDIS_PORT=6379 dart test
//
// Keys are created under a random prefix and removed at the end.

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:dart_debounce_throttle_redis/dart_debounce_throttle_redis.dart';
import 'package:redis/redis.dart';
import 'package:test/test.dart';

final _host = Platform.environment['REDIS_HOST'] ?? 'localhost';
final _port = int.tryParse(Platform.environment['REDIS_PORT'] ?? '');

void main() {
  group(
    'RedisRateLimiterStore',
    skip: _port == null ? 'set REDIS_PORT to run against a real Redis' : null,
    () {
      final prefix = 'ddt-test-${Random().nextInt(1 << 32)}:';
      late Command redis;
      late RedisRateLimiterStore store;

      Future<Command> connect() async {
        final connection = RedisConnection();
        final command = await connection.connect(_host, _port);
        addTearDown(connection.close);
        return command;
      }

      setUp(() async {
        redis = await connect();
        store = RedisRateLimiterStore(redis: redis, keyPrefix: prefix);
      });

      DistributedRateLimiter limiter(
        String key, {
        AsyncRateLimiterStore? from,
        int maxTokens = 3,
        int refillRate = 1,
        Duration refillInterval = const Duration(days: 1),
      }) {
        addTearDown(() async {
          final cleaner = RedisConnection();
          await (await cleaner.connect(_host, _port))
              .send_object(['DEL', '$prefix$key']);
          await cleaner.close();
        });
        return DistributedRateLimiter(
          key: key,
          store: from ?? store,
          maxTokens: maxTokens,
          refillRate: refillRate,
          refillInterval: refillInterval,
          storeTimeout: const Duration(seconds: 10),
          // A failure must fail the test, not be answered by the policy.
          onError: Error.throwWithStackTrace,
        );
      }

      test('separate connections never hand out more than maxTokens', () async {
        // Nothing refills during the test, and nothing in this process keeps
        // the calls apart: only Redis can.
        final limiters = [
          for (var i = 0; i < 10; i++)
            limiter(
              'race',
              from: RedisRateLimiterStore(
                redis: await connect(),
                keyPrefix: prefix,
              ),
              maxTokens: 100,
            ),
        ];
        final answers = await Future.wait([
          for (var i = 0; i < 40; i++)
            for (final l in limiters) l.tryAcquire(),
        ]);
        expect(answers.where((acquired) => acquired), hasLength(100));
        expect(await limiters.first.availableTokens, 0);
      });

      test('takes several tokens at once or none', () async {
        final l = limiter('several', maxTokens: 10);
        expect(await l.tryAcquire(7), isTrue);
        expect(await l.tryAcquire(4), isFalse);
        expect(await l.availableTokens, 3);
        expect(await l.tryAcquire(3), isTrue);
      });

      test('refills over time, but not above maxTokens', () async {
        final l = limiter(
          'refill',
          maxTokens: 2,
          refillRate: 2,
          refillInterval: const Duration(seconds: 1),
        );
        expect(await l.tryAcquire(2), isTrue);
        expect(await l.canAcquire, isFalse);
        final wait = await l.timeUntilNextToken;
        expect(wait, greaterThan(Duration.zero));
        expect(wait, lessThanOrEqualTo(const Duration(milliseconds: 500)));

        await Future<void>.delayed(wait + const Duration(milliseconds: 20));
        expect(await l.tryAcquire(), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        expect(await l.availableTokens, 2);
      });

      test('keeps the time to the microsecond', () async {
        final l = limiter('format');
        final before = await _time(redis);
        await l.tryAcquire();
        final after = await _time(redis);

        final value = await redis.get('${prefix}format') as String;
        expect(value, matches(RegExp(r'^2,\d{16}$')));
        expect(
          int.parse(value.split(',').last),
          inInclusiveRange(before, after),
        );
      });

      test('a key expires when its bucket would be full', () async {
        final l = limiter(
          'ttl',
          maxTokens: 10,
          refillRate: 2,
          refillInterval: const Duration(seconds: 10),
        );
        await l.tryAcquire(4); // 20 seconds to refill
        final ttl = await redis.send_object(['PTTL', '${prefix}ttl']) as int;
        expect(ttl, inInclusiveRange(15000, 20001));
      });

      test('looking and being rejected write nothing', () async {
        final l = limiter('peek', maxTokens: 1);
        expect(await l.availableTokens, 1);
        expect(await redis.get('${prefix}peek'), isNull);

        await l.tryAcquire();
        final value = await redis.get('${prefix}peek');
        expect(await l.tryAcquire(), isFalse);
        expect(await l.canAcquire, isFalse);
        expect(await redis.get('${prefix}peek'), value);
        final ttl = await redis.send_object(['PTTL', '${prefix}peek']) as int;
        expect(ttl, greaterThan(0));
      });

      test('reads the state of 2.x and treats garbage as a full bucket',
          () async {
        final l = limiter('old', maxTokens: 9);
        await redis.set('${prefix}old', '1.5,${await _time(redis)}');
        expect(await l.availableTokens, 1);
        for (final garbage in ['garbage', 'a,b', ',']) {
          await redis.set('${prefix}old', garbage);
          expect(await l.availableTokens, 9, reason: garbage);
        }
      });

      test('a time in the future neither adds nor removes tokens', () async {
        final l = limiter('future', maxTokens: 9);
        final future = await _time(redis) + 3600 * 1000000;
        await redis.set('${prefix}future', '2,$future');
        expect(await l.availableTokens, 2);
      });

      test('reset fills only its own bucket', () async {
        final a = limiter('a', maxTokens: 1);
        final b = limiter('b', maxTokens: 1);
        await a.tryAcquire();
        await b.tryAcquire();
        await a.reset();
        expect(await a.canAcquire, isTrue);
        expect(await b.canAcquire, isFalse);
      });

      test('a Redis error reaches the policy of the limiter', () async {
        final l = limiter('type');
        await redis.send_object(['LPUSH', '${prefix}type', 'x']);
        final errors = <Object>[];
        final closed = DistributedRateLimiter(
          key: 'type',
          store: store,
          maxTokens: 1,
          onStoreFailure: StoreFailurePolicy.deny,
          onError: (e, _) => errors.add(e),
        );
        expect(await closed.tryAcquire(), isFalse);
        expect(errors.single.toString(), contains('WRONGTYPE'));
        await l.reset();
      });

      test('a lost connection is a failure, not a hang', () async {
        final errors = <Object>[];
        final broken = await connect();
        final id = await broken.send_object(['CLIENT', 'ID']);
        await redis.send_object(['CLIENT', 'KILL', 'ID', '$id']);

        for (final policy in StoreFailurePolicy.values) {
          final l = DistributedRateLimiter(
            key: 'lost',
            store: RedisRateLimiterStore(redis: broken, keyPrefix: prefix),
            maxTokens: 1,
            storeTimeout: const Duration(milliseconds: 200),
            onStoreFailure: policy,
            onError: (e, _) => errors.add(e),
          );
          expect(await l.tryAcquire(), policy == StoreFailurePolicy.allow);
        }
        expect(errors, hasLength(2));
      });
    },
  );
}

Future<int> _time(Command redis) async {
  final parts = await redis.send_object(['TIME']) as List;
  return int.parse('${parts[0]}') * 1000000 + int.parse('${parts[1]}');
}
