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
    for attempt in {1..60}; do
        if [[ -s $root/build/$side/bus ]]; then
            test_bus=$(cat "$root/build/$side/bus")
            owner=$(gdbus call --address "$test_bus" --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
                --method org.freedesktop.DBus.NameHasOwner org.kde.kdeconnect 2>/dev/null || true)
            if [[ $owner == '(true,)' ]]; then break; fi
        fi
        sleep 0.2
    done
    [[ ${owner-} == '(true,)' ]]
    DBUS_SESSION_BUS_ADDRESS="$test_bus" "$app" --cli doctor --json >/dev/null
done
bus_a=$(cat build/e2e/bus)
bus_b=$(cat build/e2e-peer/bus)
state_a="$root/build/e2e/state"
state_b="$root/build/e2e-peer/state"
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
# When two peers share a host, use its active IPv4 address in addition to broadcast.
local_ip=$(ip -o -4 addr show up scope global | awk 'NR == 1 { split($4, address, "/"); print address[1] }')
if [[ -n $local_ip ]]; then
    a address "$local_ip" >/dev/null
    b address "$local_ip" >/dev/null
fi
for attempt in {1..12}; do
    a discover >/dev/null
    sleep 0.4
    a_ready=$(a status "$b_id" | jq -r '.result.isReachable' || true)
    b_ready=$(b status "$a_id" | jq -r '.result.isReachable' || true)
    if [[ $a_ready == true && $b_ready == true ]]; then break; fi
    b discover >/dev/null
    sleep 0.8
done
wait_value a "$b_id" '.result.isReachable' >/dev/null
wait_value b "$a_id" '.result.isReachable' >/dev/null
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
a permissions "$b_id" clipboard on >/dev/null
b permissions "$a_id" clipboard on >/dev/null
[[ $(gdbus call --address "$bus_a" --dest org.kde.kdeconnect \
    --object-path "/modules/kdeconnect/devices/$b_id/clipboard" \
    --method org.kde.kdeconnect.device.clipboard.sendClipboardText 'Dmon Plus test clipboard') == '(true,)' ]]
echo 'Manual clipboard text was accepted by the paired transport.'
mkdir -p build/e2e/fixtures build/e2e-peer/received
printf 'Dmon Plus test file\n' > build/e2e/fixtures/e2e.txt
if a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"; then echo 'Unauthorized send succeeded' >&2; exit 1; fi
a permissions "$b_id" files on
# Leave sharing disabled at the receiver so the real upload stays queued.
a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"
share_path="/modules/kdeconnect/devices/$b_id/share"
share_iface=org.kde.kdeconnect.device.share
queue=$(gdbus call --address "$bus_a" --dest org.kde.kdeconnect --object-path "$share_path" --method "$share_iface.activeTransfers")
transfer_id=$(sed -n "s/.*'id': <'\\([^']*\\)'>.*/\\1/p" <<<"$queue")
[[ $transfer_id =~ ^[0-9a-f-]{36}$ ]]
[[ $(gdbus call --address "$bus_a" --dest org.kde.kdeconnect --object-path "$share_path" --method "$share_iface.cancelTransfer" "$transfer_id") == '(true,)' ]]
a transfers | jq -e '.result[] | select(.name == "e2e.txt" and .direction == "sent" and .state == "cancelled")' >/dev/null
echo 'Queued upload was cancelled and recorded in history.'
b permissions "$a_id" files on
DBUS_SESSION_BUS_ADDRESS="$bus_b" gdbus call --session --dest org.kde.kdeconnect --object-path "/modules/kdeconnect/devices/$a_id/share" --method org.kde.kdeconnect.device.share.setDestination "$root/build/e2e-peer/received"
a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"
for attempt in {1..35}; do [[ -f build/e2e-peer/received/e2e.txt ]] && break; sleep 0.2; done
cmp build/e2e/fixtures/e2e.txt build/e2e-peer/received/e2e.txt
a transfers | jq -e '.result[] | select(.name == "e2e.txt" and .direction == "sent" and .state == "done")' >/dev/null
b transfers | jq -e '.result[] | select(.name == "e2e.txt" and .state == "done" and .bytes == 20)'
printf 'Dmon Plus second version\n' > build/e2e/fixtures/e2e.txt
a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"
for attempt in {1..35}; do [[ $(find build/e2e-peer/received -maxdepth 1 -type f | wc -l) -ge 2 ]] && break; sleep 0.2; done
[[ $(find build/e2e-peer/received -maxdepth 1 -type f | wc -l) -eq 2 ]]
grep -q '^Dmon Plus test file$' build/e2e-peer/received/e2e.txt
dd if=/dev/zero of=build/e2e/fixtures/large.bin bs=1M count=16 status=none
start=$(date +%s%N)
a send "$b_id" "$root/build/e2e/fixtures/large.bin"
for attempt in {1..80}; do [[ -f build/e2e-peer/received/large.bin ]] && break; sleep 0.2; done
cmp build/e2e/fixtures/large.bin build/e2e-peer/received/large.bin
elapsed=$(( ($(date +%s%N) - start) / 1000000 ))
printf 'Transferred and compared 16 MiB between host-local peers in %s ms.\n' "$elapsed"
a unpair "$b_id"
wait_value b "$a_id" '(.result.isPaired | not)' >/dev/null
echo 'Unpairing revoked both peer records.'
b pair "$a_id"
wait_value a "$b_id" '.result.isPairRequestedByPeer' >/dev/null
code=$(a status "$b_id" | jq -r '.result.verificationKey')
a accept "$b_id" "$code"
wait_value b "$a_id" '.result.isPaired' >/dev/null
if a send "$b_id" "$root/build/e2e/fixtures/e2e.txt"; then
    echo 'A revoked permission was restored by re-pairing' >&2
    exit 1
fi
a unpair "$b_id"
echo 'Re-pairing requires sharing permission again.'
