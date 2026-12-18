#!/usr/bin/env bash
set -euo pipefail

test_script=$1
shift
export WINDHALOS_LAN_EXCHANGE="$WINDHALOS_TEST_HOME/exchange"
mkdir -p "$WINDHALOS_LAN_EXCHANGE"

run_peer() {
    local role=$1
    shift
    local data="$WINDHALOS_TEST_HOME/$role"
    mkdir -p "$data"
    touch "$data/.windhalos-test"
    WINDHALOS_LAN_ROLE="$role" WINDHALOS_TEST_HOME="$data" XDG_DATA_HOME="$data" \
        XDG_CONFIG_HOME="$data/config" XDG_CACHE_HOME="$data/cache" \
        "$@" --script "$test_script" >"$WINDHALOS_OUTPUT/lan-$role.log" 2>&1
}

run_peer host "$@" --headless &
host=$!
run_peer guest "$@" &
guest=$!
trap 'kill "$host" "$guest" 2>/dev/null || true' EXIT
status=0
wait "$host" || status=$?
wait "$guest" || status=$?
cat "$WINDHALOS_OUTPUT"/lan-{host,guest}.log
if ((status)); then exit "$status"; fi
echo "LAN COMPLETE"
