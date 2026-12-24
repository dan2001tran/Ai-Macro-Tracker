#!/usr/bin/env bash
# Starts and stops the CI dev server on Dan's MacBook. Used by ios.yml and walkthrough.yml, from
# server/: nothing else ends the server when a job does.
#
#   ci-server.sh start   stops leftovers of earlier runs, then starts wrangler in the background
#                        on a free port (log: wrangler.log, port: $RUNNER_TEMP/ci-server.port,
#                        address for later steps: SERVER_URL)
#   ci-server.sh stop    stops the server; does nothing when none is running
#
# This runner does one job at a time, so any wrangler running from its _work folder is either
# this job's own or a leftover.
set -euo pipefail

PID_FILE="${RUNNER_TEMP:?}/ci-server.pid"
PORT_FILE="$RUNNER_TEMP/ci-server.port"
# Dan's own servers, never to be stopped.
PROTECTED_PORTS=8787,8899

WORK=$(dirname "$RUNNER_TEMP")
# Everything below trusts WORK to be the runner's folder, so refuse any other layout.
if [[ "$RUNNER_TEMP" != /*/_temp || "${GITHUB_WORKSPACE:?}" != "$WORK"/* ]]; then
  echo "::error::ci-server.sh only runs inside a GitHub Actions runner's work folder"
  exit 1
fi

listeners() { /usr/sbin/lsof -nP -t -iTCP:"$1" -sTCP:LISTEN || true; }

# True for a wrangler dev process (npx, node, esbuild or workerd) run from this runner's folder.
ours() {
  local name command cwd
  name=$(ps -o ucomm= -p "$1" | xargs)
  command=$(ps -ww -o command= -p "$1")
  case "$name" in
    workerd | esbuild) ;;
    node) [[ "$command" == *wrangler*" dev "* ]] || return 1 ;;
    *) return 1 ;;
  esac
  cwd=$(/usr/sbin/lsof -a -p "$1" -d cwd -Fn | sed -n 's/^n//p')
  [[ "$cwd/" == "$WORK"/* || "$command" == *"$WORK"/* ]]
}

# The process and all its descendants.
tree() {
  echo "$1"
  local child
  for child in $(pgrep -P "$1"); do tree "$child"; done
}

# The whole wrangler (its topmost process and everything below) behind each protected port.
protected() {
  local pid parent
  for pid in $(listeners "$PROTECTED_PORTS"); do
    while parent=$(ps -o ppid= -p "$pid" | xargs) && [ -n "$parent" ] && ours "$parent"; do pid=$parent; done
    tree "$pid"
  done
}

candidates() {
  # What start recorded. A reused PID or port is harmless: ours filters it out.
  if [ -s "$PID_FILE" ]; then tree "$(cat "$PID_FILE")"; fi
  if [ -s "$PORT_FILE" ]; then listeners "$(cat "$PORT_FILE")"; fi
  # Servers with no record: the runner empties RUNNER_TEMP between jobs, and workerd can outlive
  # wrangler. Uses ps because pgrep misses npx, which renames itself.
  ps -U "$(id -u)" -o pid=,ucomm= | awk '$2 ~ /^(node|workerd|esbuild)$/ { print $1 }'
}

stop() {
  local pid keep mine=()
  keep=" $(protected | xargs) "
  for pid in $(candidates | sort -un); do
    if [[ "$keep" != *" $pid "* ]] && ours "$pid"; then mine+=("$pid"); fi
  done
  rm -f "$PID_FILE" "$PORT_FILE"
  [ ${#mine[@]} -gt 0 ] || return 0
  echo "Stopping CI dev server processes: ${mine[*]}"
  kill "${mine[@]}" 2>/dev/null || true
  # One that ignores TERM for 5 seconds gets KILL.
  for _ in $(seq 1 10); do kill -0 "${mine[@]}" 2>/dev/null || return 0; sleep 0.5; done
  for pid in "${mine[@]}"; do if ours "$pid"; then kill -9 "$pid" 2>/dev/null || true; fi; done
}

case "${1:-}" in
  start)
    stop
    # Any free port: the Mac runs other things, and a fixed port was sometimes taken. It also
    # keeps a dev server Dan runs on wrangler's default 8787 from being seeded.
    port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
    echo "$port" > "$PORT_FILE"
    echo "SERVER_URL=http://127.0.0.1:$port" >> "$GITHUB_ENV"
    npx wrangler dev --port "$port" --show-interactive-dev-session=false > wrangler.log 2>&1 &
    echo $! > "$PID_FILE"
    ;;
  stop) stop ;;
  *) echo "usage: ci-server.sh start|stop" >&2; exit 2 ;;
esac
