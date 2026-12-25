#!/usr/bin/env bash
# Prints the UDID of CI's own simulator on the newest iOS runtime, creating it if needed:
#
#   ci-simulator.sh       "CI iPhone", which takes the README screenshots and the walkthrough
#   ci-simulator.sh duo   "CI iPhone Duo"
#
# CI uses its own devices so it never boots, restyles or erases a simulator that someone uses by
# hand on the same Mac. Ones left on older runtimes, or of another model, are deleted.
set -euo pipefail

# The models CI uses, recorded only here (level: how loudly to report one this Mac lacks). Another iPhone would change the README screenshots' size.
case "${1:-iphone}" in
  iphone) name="CI iPhone" type=com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro level=error ;;
  duo) name="CI iPhone Duo" type=com.apple.CoreSimulator.SimDeviceType.iPhone-Duo level=warning ;;
  *) echo "usage: ci-simulator.sh [iphone|duo]" >&2; exit 2 ;;
esac
devices=$(xcrun simctl list devices available -j)

# The app's iOS deployment target, from ios/project.yml (deploymentTarget: iOS: "26.0").
min=$(awk '/deploymentTarget:/ {f=1; next} f && /iOS:/ {gsub(/[^0-9.]/, "", $2); print $2; exit}' \
  "$(dirname "$0")/../../ios/project.yml")
test -n "$min" || { echo "::error::No iOS deploymentTarget in ios/project.yml" >&2; exit 1; }

# Newest installed iOS runtime that can run the app (numeric version compare, so 26.10 > 26.2).
runtime=$(xcrun simctl list runtimes available -j | jq -r --arg min "$min" '
  def v: [scan("[0-9]+") | tonumber];
  [.runtimes[] | select(.platform == "iOS" and (.version | v) >= ($min | v))]
  | sort_by(.version | v) | last | .identifier // empty')
if [ -z "$runtime" ]; then
  echo "::error::No iOS simulator runtime for iOS $min or newer is installed on this Mac. Install one in Xcode > Settings > Components, or run: xcodebuild -downloadPlatform iOS" >&2
  exit 1
fi

udid=$(jq -r --arg r "$runtime" --arg n "$name" --arg t "$type" \
  '.devices[$r] // [] | map(select(.name == $n and .deviceTypeIdentifier == $t)) | .[0].udid // empty' <<< "$devices")

if [ -z "$udid" ]; then
  udid=$(xcrun simctl create "$name" "$type" "$runtime") \
    || { echo "::$level::Could not create $name ($type, $runtime). The models are set in .github/scripts/ci-simulator.sh" >&2; exit 1; }
  echo "Created $name ($type, $runtime)" >&2
fi

jq -r --arg u "$udid" --arg n "$name" \
  '.devices[][] | select(.name == $n and .udid != $u) | .udid' <<< "$devices" \
  | while read -r old; do xcrun simctl delete "$old" || true; done

# A cancelled job can leave its xcodebuild running (its parent becomes 1), and it kills the next
# job's app and test runner on the same simulator. The runner does one job at a time, so an orphan
# aimed at CI's own device is always stale. Other Xcode work on the Mac is left alone.
stale=$(ps -A -ww -o pid=,ppid=,ucomm=,command= \
  | awk -v u="id=$udid" '$2 == 1 && $3 == "xcodebuild" && index($0, u) {print $1}')
if [ -n "$stale" ]; then
  echo "Ending xcodebuild left by a cancelled job: $(tr '\n' ' ' <<< "$stale")" >&2
  xargs kill -9 <<< "$stale" 2>/dev/null || true
fi

echo "$udid"
