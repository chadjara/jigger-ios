#!/usr/bin/env bash
# app-guard.sh <output folder>
# Runs beside the tests and watches the app's memory and CPU. The simulator, unlike a real iPhone, never stops
# an app that keeps taking memory: it takes the whole Mac down instead, and every log with it. So when the app
# runs away, this records what it was doing and then stops it. The test in progress fails, as it should.
#   GUARD_MB     Memory at which the app is stopped (a healthy run stays far below it).
#   GUARD_EVERY  Seconds between looks.
set -u
out="$1"; mkdir -p "$out"
limit_mb="${GUARD_MB:-1500}"; every="${GUARD_EVERY:-5}"
log="$out/app-usage.txt"; busy=0; busy_saved=""; last_pid=""; looks=0

record() { # record <pid> <why>
  local file="$out/sample-$(date -u +%H%M%S)-$2.txt"
  sample "$1" 3 -mayDie -file "$file" >/dev/null 2>&1 || true
  echo "::warning::The app was $2; what it was doing is saved in $(basename "$file")."
}

top_five() { # top_five <column to sort by>
  ps -axwwo pcpu=,rss=,comm= | sort -rn -k"$1" | head -5 | awk '{n=split($0,p,"/"); printf "    %5s%% CPU %5d MB  %s\n", $1, $2/1024, (n>1 ? p[n] : $3)}'
}

machine() { # what the whole Mac is doing
  echo "$(date -u +%T) MAC load $(uptime | sed 's/.*averages*: *//') | $(sysctl -n vm.swapusage 2>/dev/null) | disk free $(df -h / | awk 'NR==2 {print $4}')"
  echo "  busiest:"; top_five 1
  echo "  largest:"; top_five 2
}

while sleep "$every"; do
  looks=$((looks + 1))
  read -r pid rss cpu _ <<< "$(ps -axwwo pid=,rss=,pcpu=,comm= | awk '$4 ~ /(^|\/)Jigger$/ {print; exit}')"
  [ $((looks % 6)) -eq 1 ] && machine >> "$log"
  [ -n "${pid:-}" ] || { busy=0; continue; }
  mb=$((rss / 1024)); echo "$(date -u +%T) Jigger[$pid] $mb MB ${cpu}% CPU" >> "$log"
  if [ "$mb" -gt "$limit_mb" ]; then
    record "$pid" "using-${mb}MB"
    kill -9 "$pid" 2>/dev/null
    echo "::error::The app reached $mb MB and was stopped before it could take the Mac down."
    busy=0; continue
  fi
  # Flat out for 30 seconds or more: record it once per launch, and let the test decide. Starting up is always
  # busy, so each launch counts from zero.
  if [ "$pid" != "$last_pid" ]; then busy=0; last_pid="$pid"; fi
  if [ "${cpu%.*}" -ge 90 ]; then busy=$((busy + every)); else busy=0; fi
  if [ "$busy" -ge 30 ] && [ "$busy_saved" != "$pid" ]; then record "$pid" "busy-for-${busy}s"; busy_saved="$pid"; fi
done
