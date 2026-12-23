#!/usr/bin/env bash
# boot-simulator.sh <simulator id>
# Starts a simulator and gives the Mac time to settle before any test begins. A freshly started simulator
# launches dozens of Apple's own widgets and services at once, and GitHub's Mac image from 16 December 2026
# struggles to get through that: with an iOS 27.0 simulator the load stays above 400 on 3 cores until the
# Mac stops answering (https://github.com/actions/runner-images/issues/15553). An iOS 27.2 simulator, started
# ahead of the tests like this, does get through.
#   SETTLE_LOAD     Load at which the Mac counts as settled.
#   SETTLE_MINUTES  Longest wait for that; the tests then start anyway.
#   GUARD_DIR       When set, app-guard.sh records there what the Mac is busy with meanwhile.
set -uo pipefail
udid="$1"
target="${SETTLE_LOAD:-12}"; limit="${SETTLE_MINUTES:-6}"
if [ -n "${GUARD_DIR:-}" ]; then
  "$(dirname "$0")/app-guard.sh" "$GUARD_DIR" &
  guard=$!
  trap 'kids="$(pgrep -P "$guard")"; kill "$guard" $kids 2>/dev/null' EXIT
fi
load() { sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}'; }

echo "$(date -u +%T) starting the simulator (load $(load))"
xcrun simctl boot "$udid" || true   # already started is fine
xcrun simctl bootstatus "$udid" -b
echo "$(date -u +%T) started (load $(load))"

end=$((SECONDS + limit * 60))
while now="$(load)"; ! awk -v n="${now:-0}" -v t="$target" 'BEGIN {exit !(n < t)}'; do
  if [ "$SECONDS" -ge "$end" ]; then
    echo "$(date -u +%T) still busy (load $now) after $limit minutes; starting the tests anyway"
    exit 0
  fi
  sleep 10
done
echo "$(date -u +%T) settled (load $now)"
