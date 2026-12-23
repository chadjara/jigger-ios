#!/usr/bin/env bash
# boot-simulator.sh <simulator id>
# Starts a simulator without the home-screen widgets, push and maps services, and gives the Mac a chance to
# settle before any test begins. Jigger uses none of those services. Left on, they start dozens of Apple's own
# widgets at once, and GitHub's Mac image from 16 December 2026 never recovers from it (load above 400 on
# 3 cores, then "lost communication"): https://github.com/actions/runner-images/issues/15553
#   SETTLE_LOAD     Load at which the Mac counts as settled.
#   SETTLE_MINUTES  Longest wait for that; the tests then start anyway.
#   GUARD_DIR       When set, app-guard.sh records there what the Mac is busy with meanwhile.
set -uo pipefail
udid="$1"
off=(com.apple.chronod com.apple.apsd com.apple.geod)   # widgets, push, maps
target="${SETTLE_LOAD:-12}"; limit="${SETTLE_MINUTES:-6}"
if [ -n "${GUARD_DIR:-}" ]; then
  "$(dirname "$0")/app-guard.sh" "$GUARD_DIR" &
  guard=$!
  trap 'kids="$(pgrep -P "$guard")"; kill "$guard" $kids 2>/dev/null' EXIT
fi
load() { sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}'; }

echo "$(date -u +%T) starting the simulator (load $(load))"
xcrun simctl boot "$udid" "${off[@]/#/--disabledJob=}" || true   # already started is fine
xcrun simctl bootstatus "$udid" -b
echo "$(date -u +%T) started (load $(load))"

end=$((SECONDS + limit * 60))
while now="$(load)"; ! awk -v n="${now:-0}" -v t="$target" 'BEGIN {exit !(n < t)}'; do
  if [ "$SECONDS" -ge "$end" ]; then
    echo "::warning::The Mac was still busy (load $now) $limit minutes after the simulator started."
    exit 0
  fi
  sleep 10
done
echo "$(date -u +%T) settled (load $now)"
