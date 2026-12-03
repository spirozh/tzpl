#!/usr/bin/env bash
# Pump-resume caller-PC GC regression.
#
# A blocking await (op_future_block) pumps the async loop on its own thread.
# While the pump runs a resumed coroutine, the awaiting frame is NOT the top
# frame: its stack map is reachable only through the resumed coroutine's
# caller PC. If the pump pushes that frame without one, the GC root scan skips
# the awaiting frame, a collection inside the coroutine sweeps a runtime-built
# String held only in its registers, and the script reads freed memory after
# the await resolves -- an empty or garbage value here, a fault under load.
#
# 139 (SIGSEGV) and an empty keep are the failures this test exists for.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="${TZPL_BUILD_DIR:-$ROOT/build}/app/tzpl_app"
SCRIPTS="$ROOT/integration-tests/scripts"
MODS=(-I "$ROOT/lang/modules" -I "$ROOT/bridge/modules")

[ -x "$APP" ] || { echo "tzpl_app not built at $APP"; exit 1; }

TIMEOUT_CMD=""
if command -v gtimeout &>/dev/null; then
    TIMEOUT_CMD="gtimeout"
elif command -v timeout &>/dev/null; then
    TIMEOUT_CMD="timeout"
fi
if [ -z "$TIMEOUT_CMD" ]; then
    echo "GC PUMP CALLER PC TEST SKIP (no timeout/gtimeout command)"
    exit 0
fi

out=$(mktemp)
trap 'rm -f "$out"' EXIT

set +e
"$TIMEOUT_CMD" 10 "$APP" --nogui --no-audio "${MODS[@]}" \
    "$SCRIPTS/gc_pump_caller_pc.x" >"$out" 2>&1
rc=$?
set -e

if [ "$rc" -ne 0 ]; then
    cat "$out"
    echo "GC PUMP CALLER PC TEST FAIL (app exited with status $rc)"
    exit 1
fi
for want in "GC-PUMP: churn resumed" "GC-PUMP: keep=[AAAAAAAA]" "GC-PUMP: done"; do
    if ! grep -qF "$want" "$out"; then
        cat "$out"
        echo "GC PUMP CALLER PC TEST FAIL (missing: $want)"
        exit 1
    fi
done
echo "GC PUMP CALLER PC TEST PASS"
