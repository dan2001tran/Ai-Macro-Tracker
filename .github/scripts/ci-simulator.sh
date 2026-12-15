#!/usr/bin/env bash
# Prints the UDID of an iPhone simulator named "CI iPhone" on the newest iOS runtime, creating
# it if needed. CI uses its own device so it never boots, restyles or erases a simulator that
# someone uses by hand on the same Mac. CI iPhones left on older runtimes are deleted.
set -euo pipefail

name="CI iPhone"
devices=$(xcrun simctl list devices available -j)

# Newest iOS runtime that has devices (numeric sort on the version in the key, so 26.10 > 26.2).
runtime=$(xcrun simctl list runtimes available -j \
  | jq -r '[.runtimes[] | select(.platform == "iOS")] | sort_by(.version | [scan("[0-9]+") | tonumber]) | last | .identifier // empty')
test -n "$runtime" || { echo "::error::No iOS simulator runtime is installed" >&2; exit 1; }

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
