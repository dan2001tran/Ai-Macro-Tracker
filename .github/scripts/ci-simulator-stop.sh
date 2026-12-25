#!/usr/bin/env bash
# Shuts down a CI simulator at the end of an iOS test step:
#
#   trap '../.github/scripts/ci-simulator-stop.sh "$UDID" $?' EXIT
#
# When the step failed, first prints what else on the Mac was running xcodebuild and how busy the
# Mac was. The job log is public, so it shows pids, parents and whether each one targets this
# simulator, never command lines.
udid=$1
status=${2:-0}

if [ "$status" -ne 0 ]; then
  echo "::group::xcodebuild processes and load on this Mac"
  for pid in $(pgrep -x xcodebuild); do
    on_ci=no
    ps -ww -o command= -p "$pid" 2>/dev/null | grep -q "id=$udid" && on_ci=yes
    echo "xcodebuild pid $pid, parent $(ps -o ppid= -p "$pid" | tr -d ' '), on this simulator: $on_ci"
  done
  uptime
  memory_pressure -Q || true
  echo "::endgroup::"
fi

xcrun simctl shutdown "$udid" || true
