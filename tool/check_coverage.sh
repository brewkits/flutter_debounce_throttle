#!/usr/bin/env bash
# Runs a package's tests and fails if less than the given share of lines is
# covered. Usage: tool/check_coverage.sh <package> [minimum percent]
set -euo pipefail

package="${1:?package name}"
minimum="${2:-95}"
cd "$(dirname "$0")/../packages/$package"

mkdir -p coverage
if grep -q '^  flutter:$' pubspec.yaml; then
  flutter test --coverage
else
  dart test --coverage-path=coverage/lcov.info
fi

awk -F'[:,]' -v min="$minimum" -v name="$package" '
  /^DA:/ { total++; if ($3 > 0) hit++ }
  END {
    if (!total) { print "No coverage data for " name; exit 1 }
    percent = 100 * hit / total
    printf "%s: %.1f%% of lines covered (minimum %s%%)\n", name, percent, min
    exit percent < min
  }' coverage/lcov.info
