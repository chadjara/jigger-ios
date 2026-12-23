#!/usr/bin/env bash
# run-tests.sh <result bundle> <xcodebuild arguments...>
# Runs the already-built tests. Xcode's test runner sometimes dies while it is still starting up on a freshly
# booted simulator, before any test has begun; only then is it started once more. A test that ran and failed is
# never retried.
set -uo pipefail
bundle="$1"; shift
log="$(mktemp)"
for attempt in 1 2; do
  xcodebuild test-without-building "$@" -resultBundlePath "$bundle" -parallel-testing-enabled NO -quiet 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  [ "$status" -eq 0 ] && exit 0
  if [ "$attempt" -eq 1 ] && grep -q "never finished bootstrapping" "$log"; then
    echo "::warning::The test runner stopped before any test began; starting it once more."
    rm -rf "$bundle"
    sleep 20
    continue
  fi
  exit "$status"
done
