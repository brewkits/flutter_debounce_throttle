import 'package:flutter_debounce_throttle_riverpod/flutter_debounce_throttle_riverpod.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/virtual_time.dart';

/// Mirrors the pattern shown in the README. Riverpod keeps the notifier
/// instance across rebuilds, so the field must be reassignable.
class _SearchNotifier extends Notifier<int> {
  late EventLimiterController _limiter;

  @override
  int build() {
    _limiter = ref.eventLimiter();
    return 0;
  }

  void search(void Function() action) => _limiter.debounce(
        'search',
        action,
        duration: const Duration(milliseconds: 20),
      );
}

final _provider = NotifierProvider<_SearchNotifier, int>(_SearchNotifier.new);

void main() {
  testVirtual('documented notifier survives a rebuild and gets a fresh limiter',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final log = <String>[];

    container.read(_provider);
    container.read(_provider.notifier).search(() => log.add('stale'));

    container.invalidate(_provider);
    expect(container.read(_provider), 0);

    container.read(_provider.notifier).search(() => log.add('fresh'));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(log, ['fresh']);
  });

  testVirtual('a new duration for an existing ID is applied', () async {
    final limiter = EventLimiterController.standalone();
    addTearDown(limiter.dispose);
    var calls = 0;

    limiter.debounce('x', () => calls++, duration: const Duration(minutes: 1));
    limiter.debounce('x', () => calls++, duration: Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(calls, 1);
  });
}
