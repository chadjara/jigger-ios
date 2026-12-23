#!/usr/bin/env bash
# run-tests.sh <result bundle> <xcodebuild arguments...>
# Runs the already-built tests.
#   TEST_LIMIT_MINUTES  Stop the tests after this long. Stopped this way, xcodebuild still saves its results;
#                       when the job's own limit ends the run instead, everything it learned is lost.
# Xcode's test runner sometimes dies while it is still starting up on a freshly booted simulator, before any
# test has begun; only then is it started once more. A test that ran and failed is never retried.
set -uo pipefail
bundle="$1"; shift
log="$(mktemp)"
limit="${TEST_LIMIT_MINUTES:-45}"
( sleep "$((limit * 60))"; echo "::error::Tests stopped after $limit minutes."; pkill -INT -x xcodebuild ) &
watchdog=$!
trap 'pkill -P "$watchdog" 2>/dev/null; kill "$watchdog" 2>/dev/null' EXIT
for attempt in 1 2; do
  echo "$(date -u +%T) starting tests"
  xcodebuild test-without-building "$@" -resultBundlePath "$bundle" -parallel-testing-enabled NO -quiet 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  echo "$(date -u +%T) tests ended with status $status"
  [ "$status" -eq 0 ] && exit 0
  if [ "$attempt" -eq 1 ] && grep -q "never finished bootstrapping" "$log"; then
    echo "::warning::The test runner stopped before any test began; starting it once more."
    rm -rf "$bundle"
    sleep "${RETRY_PAUSE:-20}"
    continue
  fi
  exit "$status"
done
