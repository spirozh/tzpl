#!/usr/bin/env bash
# Idle-heartbeat GC regression: after the script halts, the app sits in --wait
# while the NRT heartbeat drives a mark cycle. The top-level frame is dormant;
# scanning it with the stale PC published by the script's last blocking await
# traced a Float as an Obj* and segfaulted.
#
# Pass = still running when the watchdog fires, plus the marker line. 139 is
# the failure this test exists for.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="${TZPL_BUILD_DIR:-$ROOT/build}/app/tzpl_app"
SCRIPTS="$ROOT/integration-tests/scripts"
MODS=(-I "$ROOT/lang/modules" -I "$ROOT/bridge/modules")

[ -x "$APP" ] || { echo "tzpl_app not built at $APP"; exit 1; }

# --wait keeps the process alive so the idle heartbeat can run. Need a watchdog
# to stop it again; mirror lang/tests/run_tests.sh's timeout discovery.
TIMEOUT_CMD=""
if command -v gtimeout &>/dev/null; then
    TIMEOUT_CMD="gtimeout"
elif command -v timeout &>/dev/null; then
    TIMEOUT_CMD="timeout"
fi
if [ -z "$TIMEOUT_CMD" ]; then
    echo "GC IDLE HEARTBEAT TEST SKIP (no timeout/gtimeout command)"
    exit 0
fi

out=$(mktemp)
trap 'rm -f "$out"' EXIT

set +e
"$TIMEOUT_CMD" 8 "$APP" --nogui --no-audio --wait "${MODS[@]}" \
    "$SCRIPTS/gc_idle_heartbeat.x" >"$out" 2>&1
rc=$?
set -e

# 124 = the watchdog killed a still-running app (what we want). 143 = the app
# was terminated by SIGTERM. Either way it did not crash on its own.
if [ "$rc" -ne 124 ] && [ "$rc" -ne 143 ]; then
    cat "$out"
    echo "GC IDLE HEARTBEAT TEST FAIL (app exited with status $rc)"
    exit 1
fi
if ! grep -qF "GC-IDLE-HEARTBEAT: no crash" "$out"; then
    cat "$out"
    echo "GC IDLE HEARTBEAT TEST FAIL (marker missing)"
    exit 1
fi
echo "GC IDLE HEARTBEAT TEST PASS"
