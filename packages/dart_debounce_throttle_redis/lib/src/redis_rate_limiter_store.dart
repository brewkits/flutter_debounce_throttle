import 'package:dart_debounce_throttle/dart_debounce_throttle.dart';
import 'package:redis/redis.dart';

/// Keeps the token buckets of `DistributedRateLimiter` in Redis.
///
/// ```dart
/// final redis = await RedisConnection().connect('localhost', 6379);
/// final store = RedisRateLimiterStore(redis: redis);
/// ```
///
/// Reading, refilling and taking happen in one Lua script. Redis runs scripts
/// one at a time, so the limit holds however many servers share a bucket. The
/// script uses the clock of Redis; those of your servers do not matter.
///
/// A key expires once its bucket would be full again, because a full bucket
/// and no bucket mean the same.
///
/// Needs Redis 5 or newer. Errors are not caught here: the limiter handles
/// them with its `onStoreFailure`.
class RedisRateLimiterStore implements AsyncRateLimiterStore {
  /// The connection to use. One is enough for all limiters.
  final Command redis;

  /// Put before every key, to keep them apart from your other keys.
  final String keyPrefix;

  /// Creates a store that uses the connection [redis].
  RedisRateLimiterStore({required this.redis, this.keyPrefix = 'ratelimit:'});

  // The value is "tokens,microseconds since the epoch", as written by 2.x.
  // Lua rounds numbers to 14 digits when it turns them into text, too few for
  // the time in microseconds, hence the explicit formats.
  static const _script = '''
local wanted = tonumber(ARGV[1])
local max = tonumber(ARGV[2])
local per_micro = tonumber(ARGV[3]) / tonumber(ARGV[4])
local clock = redis.call('TIME')
local now = tonumber(clock[1]) * 1000000 + tonumber(clock[2])

local tokens = max
local state = redis.call('GET', KEYS[1])
if state then
  local comma = string.find(state, ',', 1, true)
  local saved = comma and tonumber(string.sub(state, 1, comma - 1))
  local time = comma and tonumber(string.sub(state, comma + 1))
  if saved and time then
    tokens = math.min(max, saved + math.max(0, now - time) * per_micro)
  end
end

local acquired = 0
if tokens >= wanted then
  acquired = 1
  tokens = tokens - wanted
  if wanted > 0 then
    local until_full = math.ceil((max - tokens) / per_micro / 1000) + 1
    redis.call('SET', KEYS[1],
      string.format('%.17g,%.0f', tokens, now),
      'PX', string.format('%.0f', until_full))
  end
end
return {acquired, string.format('%.17g', tokens)}
''';

  @override
  Future<RateLimitResult> tryAcquire(RateLimitRequest request) async {
    final answer = await redis.send_object([
      'EVAL',
      _script,
      '1',
      '$keyPrefix${request.key}',
      '${request.tokens}',
      '${request.maxTokens}',
      '${request.refillRate}',
      '${request.refillInterval.inMicroseconds}',
    ]) as List;
    return RateLimitResult(
      acquired: answer[0] == 1,
      remainingTokens: double.parse(answer[1] as String),
    );
  }

  @override
  Future<void> clearState(String key) async {
    await redis.send_object(['DEL', '$keyPrefix$key']);
  }
}
