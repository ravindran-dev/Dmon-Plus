# KDE Connect Android base

The native Android app applies `kdeconnect-android.patch` to KDE Connect Android 1.37.6 (`bd357fe922c3a8578d7277369a4b682ed5e3280b`). The distribution app ID is `org.dmon.plus` and the debug app ID is `org.dmon.plus.debug`. The KDE Connect protocol, pairing and base app belong to the upstream contributors.

`android/build.sh source` produces the complete patched build tree with the original notices, license texts, build scripts and Dmon assets. Attach that archive alongside each distributed APK. See the upstream license inventory for file-level GPL terms and additional notices. [KDE Connect Android source](https://invent.kde.org/network/kdeconnect-android)

The liquid glass in `ui/backdrop` vendors [Kyant0/backdrop](https://github.com/Kyant0/backdrop) 2.0.0, copyright 2025 Kyant0, Apache-2.0, with the reduced-resolution additions of [BitChord](https://github.com/kushagrasinghx/BitChord), GPL-3.0. An APK that contains it is distributed under GPL-3.0. JetBrains Mono is licensed under the SIL Open Font License 1.1. The APK carries both licence texts in its assets.
