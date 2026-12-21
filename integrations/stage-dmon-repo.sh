#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
if [[ $# != 2 ]]; then
    printf 'Usage: %s DMON_REPO DMON_OUTPUT\n' "$0" >&2
    exit 2
fi
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
dmon=$(realpath -- "$1")
out=$(realpath -m -- "$2")
[[ -x "$dmon/linux/build/repo.sh" ]] || { printf 'Dmon repository build script not found.\n' >&2; exit 2; }
if [[ -z ${DMON_SIGN_KEY:-} && ! -s "$out/keys/fingerprint" ]]; then
    printf 'Configure the Dmon output signing key before staging.\n' >&2
    exit 2
fi
shopt -s nullglob
app=("$root"/dist/dmon-plus-[0-9]*.pkg.tar.zst)
core=("$root"/dist/dmon-plus-core-[0-9]*.pkg.tar.zst)
if [[ ${#app[@]} != 1 || ${#core[@]} != 1 ]]; then
    printf 'Build one matching pair of Dmon Plus Arch packages before staging.\n' >&2
    exit 2
fi
app_ver=$(bsdtar -xOf "${app[0]}" .PKGINFO | awk '$1 == "pkgver" {print $3}')
core_ver=$(bsdtar -xOf "${core[0]}" .PKGINFO | awk '$1 == "pkgver" {print $3}')
[[ -n $app_ver && $app_ver == "$core_ver" ]] || { printf 'Package versions differ.\n' >&2; exit 2; }
mkdir -p -- "$out/packages"
install -m644 "${app[0]}" "${core[0]}" "$out/packages/"
DMON_OUT="$out" DMON_CHANNEL=staging "$dmon/linux/build/repo.sh" build
