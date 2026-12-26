// Start Redis first, for example: docker run --rm -p 6379:6379 redis
import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:dart_debounce_throttle_redis/dart_debounce_throttle_redis.dart';
import 'package:redis/redis.dart';

Future<void> main() async {
  final connection = RedisConnection();
  final redis = await connection.connect('localhost', 6379);

  final limiter = DistributedRateLimiter(
    key: 'example-user',
    store: RedisRateLimiterStore(redis: redis),
    maxTokens: 5,
    refillRate: 1,
    refillInterval: const Duration(seconds: 1),
    onStoreFailure: StoreFailurePolicy.deny,
    onError: (error, _) => print('Redis failed: $error'),
  );

  for (var i = 1; i <= 7; i++) {
    if (await limiter.tryAcquire()) {
      print('Request $i: allowed');
    } else {
      final wait = await limiter.timeUntilNextToken;
      print('Request $i: try again in ${wait.inMilliseconds} ms');
    }
  }

  await limiter.reset();
  await connection.close();
}
