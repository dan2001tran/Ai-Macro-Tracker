#!/usr/bin/env bash
# Prints the UDID of an iPhone simulator named "CI iPhone" on the newest iOS runtime, creating
# it if needed. CI uses its own device so it never boots, restyles or erases a simulator that
# someone uses by hand on the same Mac. CI iPhones left on older runtimes are deleted.
set -euo pipefail

name="CI iPhone"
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

udid=$(jq -r --arg r "$runtime" --arg n "$name" '.devices[$r] // [] | map(select(.name == $n)) | .[0].udid // empty' <<< "$devices")

if [ -z "$udid" ]; then
  # Same model as the first iPhone Xcode set up for this runtime (what CI used before), else
  # the first iPhone the runtime supports.
  type=$(jq -r --arg r "$runtime" '.devices[$r] // [] | map(select(.name | startswith("iPhone"))) | .[0].deviceTypeIdentifier // empty' <<< "$devices")
  if [ -z "$type" ]; then
    type=$(xcrun simctl list runtimes -j \
      | jq -r --arg r "$runtime" '.runtimes[] | select(.identifier == $r) | .supportedDeviceTypes | map(select(.productFamily == "iPhone")) | .[0].identifier // empty')
  fi
  test -n "$type" || { echo "::error::No iPhone device type for $runtime" >&2; exit 1; }
  udid=$(xcrun simctl create "$name" "$type" "$runtime")
  echo "Created $name ($type, $runtime)" >&2
fi

jq -r --arg r "$runtime" --arg n "$name" \
  '.devices | to_entries[] | select(.key != $r) | .value[] | select(.name == $n) | .udid' <<< "$devices" \
  | while read -r old; do xcrun simctl delete "$old" || true; done

echo "$udid"
