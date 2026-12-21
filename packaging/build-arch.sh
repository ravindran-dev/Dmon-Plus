#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
version=0.1.0
work="$root/build/arch"
mkdir -p -- "$work" "$root/dist"
tar -C "$root" --transform="s|^|dmon-plus-${version}/|" -czf "$work/dmon-plus-$version.tar.gz" \
    CMakeLists.txt LICENSE branding cli core desktop integrations packaging plugins protocol tests widgets
sha=$(sha256sum "$work/dmon-plus-$version.tar.gz")
sed "s/@DMON_SOURCE_SHA256@/${sha%% *}/" "$root/packaging/PKGBUILD" > "$work/PKGBUILD"
cd -- "$work"
if [[ -s "$root/build/kdeconnect-kde-26.08.3.tar.xz" && ! -e kdeconnect-kde-26.08.3.tar.xz ]]; then
    cp "$root/build/kdeconnect-kde-26.08.3.tar.xz" .
fi
PKGDEST="$root/dist" makepkg "$@"
