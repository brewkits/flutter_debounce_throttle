#!/usr/bin/env bash
# Checks that an app on the oldest supported Flutter can use a package.
#
# The packages' own dev_dependencies need a newer SDK, so this builds a
# throwaway app that depends on the package the way a real user would.
#
# Usage: tool/check_min_flutter.sh <flutter_debounce_throttle|flutter_debounce_throttle_hooks>
set -euo pipefail

package="$1"
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$(mktemp -d)"
trap 'rm -rf "$app"' EXIT

mkdir "$app/test"
cat > "$app/pubspec.yaml" <<EOF
name: min_flutter_check
publish_to: none
environment:
  sdk: ^3.0.0
dependencies:
  flutter:
    sdk: flutter
  $package:
    path: $root/packages/$package
dev_dependencies:
  flutter_test:
    sdk: flutter
dependency_overrides:
  dart_debounce_throttle:
    path: $root/packages/dart_debounce_throttle
  flutter_debounce_throttle:
    path: $root/packages/flutter_debounce_throttle
EOF
cat > "$app/test/smoke_test.dart" <<EOF
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:$package/$package.dart';

void main() {
  test('compiles and runs', () {
    var calls = 0;
    final throttler = Throttler(duration: const Duration(seconds: 1));
    throttler.call(() => calls++);
    throttler.dispose();
    expect(calls, 1);
    expect(const SizedBox(), isA<Widget>());
  });
}
EOF

cd "$app"
flutter pub get
flutter test
