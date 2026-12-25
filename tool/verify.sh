#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

dart format --output=none --set-exit-if-changed \
  $(find lib test -name '*.dart' -not -path 'lib/generated/*')
flutter analyze
flutter test

tracked=$(git ls-files | grep -E '\.g\.dart$|\.freezed\.dart$|^lib/generated/' || true)
if [ -n "$tracked" ]; then
  echo "ERROR: generated files are tracked by git (they must never be committed):" >&2
  echo "$tracked" >&2
  exit 1
fi
echo "verify OK"
