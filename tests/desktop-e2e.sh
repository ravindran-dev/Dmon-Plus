#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 2 ]]; then
    printf 'Usage: %s FRONTEND PATCHED_KDECONNECTD\n' "$0" >&2
    exit 2
fi
app=$(realpath "$1")
daemon=$(realpath "$2")
root=$(mktemp -d)
cleanup() {
    for side in e2e e2e-peer; do
        if [[ -s $root/build/$side/pid ]]; then
            kill "$(cat "$root/build/$side/pid")" 2>/dev/null || true
        fi
    done
    [[ -z $session_a ]] || wait "$session_a" 2>/dev/null || true
    [[ -z $session_b ]] || wait "$session_b" 2>/dev/null || true
    rm -rf -- "$root"
}
session_a= session_b=
trap cleanup EXIT
cd -- "$root"
for side in e2e e2e-peer; do
    mkdir -p "$root/build/$side"/{config,state}
    dbus-run-session -- bash -c '
        printf "%s\n" "$DBUS_SESSION_BUS_ADDRESS" > "$1/bus"
        printf "%s\n" "$$" > "$1/pid"
        export XDG_CONFIG_HOME="$1/config" XDG_STATE_HOME="$1/state" QT_QPA_PLATFORM=offscreen
        export QT_PLUGIN_PATH="$(dirname "$2")${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
        exec "$2"' bash "$root/build/$side" "$daemon" > "$root/build/$side/daemon.log" 2>&1 &
    if [[ $side == e2e ]]; then session_a=$!; else session_b=$!; fi
done
for attempt in {1..60}; do
    if [[ -s build/e2e/bus && -s build/e2e-peer/bus ]]; then break; fi
    sleep 0.2
done
bus_a=$(cat build/e2e/bus)
bus_b=$(cat build/e2e-peer/bus)
state_a="$root/build/e2e/state"
state_b="$root/build/e2e-peer/state"
for test_bus in "$bus_a" "$bus_b"; do
    for attempt in {1..60}; do
        if DBUS_SESSION_BUS_ADDRESS="$test_bus" "$app" --cli doctor --json >/dev/null; then break; fi
        sleep 0.2
    done
done
a() { DBUS_SESSION_BUS_ADDRESS="$bus_a" XDG_STATE_HOME="$state_a" "$app" --cli --json "$@"; }
b() { DBUS_SESSION_BUS_ADDRESS="$bus_b" XDG_STATE_HOME="$state_b" "$app" --cli --json "$@"; }
self() { DBUS_SESSION_BUS_ADDRESS="$1" gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect --method org.kde.kdeconnect.daemon.selfId | cut -d "'" -f 2; }
a_id=$(self "$bus_a")
b_id=$(self "$bus_b")
wait_value() {
    local cmd=$1 id=$2 filter=$3 value
    for attempt in {1..35}; do
        value=$($cmd status "$id" | jq -er "$filter" 2>/dev/null || true)
        if [[ -n $value && $value != false && $value != null ]]; then printf '%s\n' "$value"; return; fi
        sleep 0.2
    done
    printf 'Timed out waiting for %s on %s\n' "$filter" "$cmd" >&2
    return 1
}
a discover >/dev/null
b discover >/dev/null
if ! wait_value b "$a_id" '.result.isReachable' >/dev/null; then
    wait_value a "$b_id" '.result.isReachable' >/dev/null
    first=$bus_a; bus_a=$bus_b; bus_b=$first
    first=$a_id; a_id=$b_id; b_id=$first
    first=$state_a; state_a=$state_b; state_b=$first
fi
b pair "$a_id"
wait_value a "$b_id" '.result.isPairRequestedByPeer' >/dev/null
code=$(a status "$b_id" | jq -r '.result.verificationKey')
peer_code=$(b status "$a_id" | jq -r '.result.verificationKey')
[[ -n $code && $code == "$peer_code" ]]
echo 'Matching verification codes on both peers.'
a reject "$b_id"
wait_value b "$a_id" '(.result.isPairRequested | not)' >/dev/null
echo 'Pairing rejected on both sides.'
b pair "$a_id"
wait_value a "$b_id" '.result.isPairRequestedByPeer' >/dev/null
code=$(a status "$b_id" | jq -r '.result.verificationKey')
a accept "$b_id" "$code"
wait_value a "$b_id" '.result.isPaired' >/dev/null
wait_value b "$a_id" '.result.isPaired' >/dev/null
echo 'Pairing approved on both sides.'
a ping "$b_id"
mkdir -p build/e2e/fixtures build/e2e-peer/received
printf 'Dmon Plus test file\n' > build/e2e/fixtures/e2e.txt
if a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"; then echo 'Unauthorized send succeeded' >&2; exit 1; fi
a permissions "$b_id" files on
b permissions "$a_id" files on
DBUS_SESSION_BUS_ADDRESS="$bus_b" gdbus call --session --dest org.kde.kdeconnect --object-path "/modules/kdeconnect/devices/$a_id/share" --method org.kde.kdeconnect.device.share.setDestination "$root/build/e2e-peer/received"
a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"
for attempt in {1..35}; do [[ -f build/e2e-peer/received/e2e.txt ]] && break; sleep 0.2; done
cmp build/e2e/fixtures/e2e.txt build/e2e-peer/received/e2e.txt
b transfers | jq -e '.result[] | select(.name == "e2e.txt" and .state == "done" and .bytes == 20)'
printf 'Dmon Plus second version\n' > build/e2e/fixtures/e2e.txt
a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"
for attempt in {1..35}; do [[ $(find build/e2e-peer/received -maxdepth 1 -type f | wc -l) -ge 2 ]] && break; sleep 0.2; done
[[ $(find build/e2e-peer/received -maxdepth 1 -type f | wc -l) -eq 2 ]]
grep -q '^Dmon Plus test file$' build/e2e-peer/received/e2e.txt
a unpair "$b_id"
wait_value b "$a_id" '(.result.isPaired | not)' >/dev/null
echo 'Unpairing revoked both peer records.'
