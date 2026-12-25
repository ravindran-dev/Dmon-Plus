#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
version=0.1.6
revision=bd357fe922c3a8578d7277369a4b682ed5e3280b
repo=https://github.com/KDE/kdeconnect-android.git
mode=${1:-debug}
case "$mode" in
    debug|release|source) ;;
    *) printf 'Usage: %s [debug|release|source]\n' "$0" >&2; exit 2 ;;
esac
mkdir -p -- "$root/build" "$root/dist"
work=$(mktemp -d "$root/build/android-source.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
if [[ -d "$root/build/kdeconnect-android/.git" ]] && git -C "$root/build/kdeconnect-android" cat-file -e "$revision^{commit}"; then
    repo="$root/build/kdeconnect-android"
fi
git -C "$work" init -q
git -C "$work" fetch -q --depth 1 "$repo" "$revision"
git -C "$work" -c advice.detachedHead=false checkout -q FETCH_HEAD
[[ $(git -C "$work" rev-parse HEAD) == "$revision" ]]
git -C "$work" apply --index "$root/android/kdeconnect-android.patch"
install -Dm644 "$root/branding/dmon-plus.png" "$work/src/main/res/drawable-nodpi/dmon_plus_icon.png"
install -Dm644 "$root/branding/dmon-plus-foreground.png" "$work/src/main/res/drawable-nodpi/dmon_plus_foreground.png"
for weight in Regular Medium SemiBold Bold; do
    install -Dm644 "$root/branding/fonts/JetBrainsMono-$weight.ttf" "$work/src/main/res/font/jetbrains_mono_${weight,,}.ttf"
done
install -Dm644 "$root/branding/fonts/OFL.txt" "$work/src/main/assets/JetBrainsMono-OFL.txt"
install -Dm644 "$root/branding/licenses/backdrop-Apache-2.0.txt" "$work/src/main/assets/backdrop-Apache-2.0.txt"
git -C "$work" add src/main/res/drawable-nodpi src/main/res/font src/main/assets
git -C "$work" archive --format=tar.gz --prefix=dmon-plus-android-${version}/ \
    -o "$root/dist/dmon-plus-android-${version}-source.tar.gz" "$(git -C "$work" write-tree)"
if [[ $mode == source ]]; then
    exit 0
fi
cd -- "$work"
if [[ $mode == debug ]]; then
    ./gradlew assembleDebug testDebugUnitTest --console=plain --max-workers="${DMON_PLUS_JOBS:-4}"
    install -m644 build/outputs/apk/debug/dmon-plus-android-debug.apk "$root/dist/dmon-plus-${version}-debug.apk"
else
    ./gradlew assembleRelease --console=plain --max-workers="${DMON_PLUS_JOBS:-4}"
    install -m644 build/outputs/apk/release/dmon-plus-android-release-unsigned.apk "$root/dist/dmon-plus-${version}-release-unsigned.apk"
fi
