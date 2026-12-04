#!/usr/bin/env bash
# Runs every automated check of flutter_geoatlas. Exits non-zero on the
# first failure. Usage: tool/verify.sh [--skip-web]
set -euo pipefail
cd "$(dirname "$0")/.."

step() { printf '\n== %s\n' "$1"; }

step "Formatting"
dart format --output=none --set-exit-if-changed lib test example/lib example/integration_test

step "Static analysis (--fatal-infos)"
dart analyze --fatal-infos

step "Tests on the Dart VM, with coverage"
flutter test --coverage

if [[ "${1:-}" != "--skip-web" ]]; then
  step "Tests in Chrome"
  flutter test --platform chrome
fi

step "Coverage"
awk -F: '
  /^LF:/ { found += $2 }
  /^LH:/ { hit += $2 }
  END {
    pct = found ? 100 * hit / found : 0
    printf "Lines covered: %d / %d (%.1f%%)\n", hit, found, pct
    if (pct < 85) { print "Coverage below 85%"; exit 1 }
  }
' coverage/lcov.info

printf '\nAll checks passed.\n'
