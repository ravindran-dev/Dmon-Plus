# Verification for 0.1.0 preview

The desktop build was exercised on the Arch/Dmon development host. Android was exercised on an Android 15 x86-64 emulator. The host’s existing Dmon tree and KDE Connect installation were separate from the test peers.

| Area | Executed |
| --- | --- |
| Desktop | Qt desktop launch with Wayland and offscreen platforms, Arch package build and unpack validation, desktop entry validation, structured CLI contract and device-state output |
| Trust | Live LAN discovery between separate Qt daemon instances, matching pairing codes, rejection on both peers, explicit acceptance, ping, unpairing and fresh permission opt-in after re-pairing |
| Files | Unapproved send rejected. After per-peer opt-in, a file arrived byte-for-byte, receive history reflected the saved byte count, and a duplicate name preserved the first file. A 16 MiB transfer between two peers on the same host was received and compared in 472 ms, including CLI and test overhead |
| Dmon | Dmon SDK validated the widget manifest. The native `dmon plus` integration patch applies cleanly to the audited Dmon checkout. Dmon’s staging pipeline signed both packages and the Pacman database with a development key, and all three signatures verified |
| Android | APK assembled, installed, launched and removed on Android 15. All 144 Android unit tests passed on JDK 21. Denying notification posting kept the app usable and displayed its pairing-notification status |

`tests/desktop-e2e.sh` starts two isolated session buses and daemon profiles to repeat the desktop-to-desktop checks. Run it with the built frontend and patched daemon paths on a host where LAN discovery is available.

The emulator did not establish a paired Android-to-desktop session. Physical-device testing remains for pairing, reconnection, transfers, notification privacy and replies, playback, SSHFS, and reported battery state. Live theme switching and Dmon Pulse presentation also need a full session UI test. Screen sharing, webcam, virtual controller, SwayFX input and advanced theme synchronization are not shipped. No production performance benchmark or complete security review was run.
