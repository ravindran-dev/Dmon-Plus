#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
app=$1
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export XDG_STATE_HOME="$work"
"$app" --cli --help | grep -q 'accept DEVICE VERIFICATION_CODE'
"$app" --cli transfers --json | jq -e '.ok and .result == []' >/dev/null
mkdir -p "$work/dmon-plus"
printf '%s' '[{"name":"example.txt","state":"done","bytes":7}]' > "$work/dmon-plus/transfers.json"
"$app" --cli transfers --json | jq -e '.result[0].bytes == 7' >/dev/null
set +e
reply=$("$app" --cli send --json)
code=$?
set -e
[[ "$code" == 2 ]]
jq -e '.ok == false and .error.code == 2' <<<"$reply" >/dev/null
if "$app" --cli status 'invalid/id' >/dev/null 2>&1; then
    exit 1
fi
