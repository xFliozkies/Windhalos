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

roles=(host guest)
if [[ ${WINDHALOS_TEST_INVITE:-} == 1 ]]; then roles+=(guest2 guest3); fi
pids=()
for role in "${roles[@]}"; do
    if [[ $role == guest ]]; then
        run_peer "$role" "$@" &
    else
        run_peer "$role" "$@" --headless &
    fi
    pids+=("$!")
done
trap 'kill "${pids[@]}" 2>/dev/null || true' EXIT
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=$?; done
for role in "${roles[@]}"; do cat "$WINDHALOS_OUTPUT/lan-$role.log"; done
if ((status)); then exit "$status"; fi
echo "LAN COMPLETE"
