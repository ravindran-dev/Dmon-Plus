# Verification

## Android 0.1.7 and desktop 0.1.0-9

The CPH2603 was found over Wireless debugging and mirrored over Wi-Fi with control by the desktop app's own mirror code. The window floated on SwayFX in the phone's proportions, and the Home key reached the phone. The USB cable was still attached during this check. On the phone, Open on a received PNG brought up Android's app chooser. In a test window with sample data, switching permissions moved and rebuilt no rows, and the file picker showed image, video, PDF and text previews. Desktop volume from the phone, phone sound and the phone's screen-off option have not been checked on a device.

## Android 0.1.6 and desktop 0.1.0-8 interface

The Android 0.1.6 debug APK was installed over the previous version on the CPH2603 and launched without a crash. Devices, Transfers, Settings, the sidebar, the overflow menu, About and Trusted networks were opened with the glass surfaces, and the Android unit tests passed. The connected screen was checked only with sample data. The desktop window was rendered with all 12 Dmon themes in a test harness, where its accent and background matched each theme's tokens. Pairing from the phone and opening Dmon Plus from the pairing notification have not been checked on a device with these versions.

## Preview 5 Android accessibility removal

An Android 15 emulator upgraded from the 0.1.4 debug APK to 0.1.5 in place. Android reported one Dmon Plus Accessibility service before the update and zero after it. The updated app launched successfully and its separate notification listener remained available. The assembled APK manifest contains no Accessibility service. All 144 Android unit tests passed. Payments and physical-device behavior were outside this check.

## Preview 4 transfers and mirroring

The desktop 0.1.0-5 packages and Android 0.1.4 debug APK exchanged files with a paired Android 15 emulator. Android showed the desktop permission error when sharing was disabled. With sharing enabled, the file matched byte for byte and Android displayed the desktop's save receipt. A payload that never started timed out and appeared as interrupted. The next transfer succeeded without a daemon restart. A desktop-to-Android file also matched byte for byte.

The Mirror page launched the scrcpy viewer for the emulator and stopped it through the desktop controls. Android Wireless debugging on physical hardware remains unverified. The CPH2603's Android app was left on its installed version during this round of testing.

The packaged CLI contract test, isolated Linux peer tests and 147 Android unit tests passed.

## Preview 3 interface refresh

The Android 0.1.3 debug APK was installed on the paired CPH2603. Devices, Transfers, Alerts and Settings opened from the updated dock. The connected dashboard displayed the new file, clipboard and media icons. All 144 Android unit tests passed.

The desktop 0.1.0-4 package was installed and launched on SwayFX. All six sidebar destinations opened in a Qt smoke test using the live desktop controller. The device overview was checked at regular and compact widths. The packaged CLI contract test passed, and the CPH2603 remained paired and reachable.

## Preview 2 connectivity

Preview 2 was exercised on the Arch/Dmon development host, an Android 15 emulator, and a physical CPH2603 running Android 16. The phone remained paired during the update. Pairing and revocation tests used separate daemon profiles and isolated network namespaces.

| Area | Executed |
| --- | --- |
| Desktop | Qt Quick launch on SwayFX and offscreen, updated Arch package installation, desktop entry validation, CLI contract and live device status |
| Trust | LAN discovery, equal pairing codes, rejection, approval, ping, unpairing and a fresh permission opt-in after re-pairing. The physical phone’s battery percentage and charging state agreed with Android’s reported values |
| Files | A fixture transferred between desktop and Android in both directions and matched byte for byte. Two isolated peers verified blocked transfers, cancelling a queued upload, sent and received history, and duplicate-name preservation. A 16 MiB transfer between those peers was compared in 528 ms including CLI and test overhead |
| Clipboard | The same synthetic text arrived in both directions between SwayFX and the CPH2603 after fixing the desktop D-Bus call |
| Phone folders | The desktop mounted an explicitly shared Android folder over SSHFS. A temporary fixture was written, read back and removed |
| Messages | The phone provided its conversation list and the message history for one conversation. No SMS was sent during verification |
| Notifications | A test Android notification arrived on the desktop with its content and timestamp. An inline reply reached the fixture app, and remote dismissal removed the test notification |
| Playback | The desktop selected a silent Android fixture player, received track metadata and confirmed pause and play. Android controlled a silent desktop MPRIS fixture and confirmed pause, seek and play |
| Ringing | A desktop ring request opened the CPH2603’s ringing screen. The test closed the screen to stop the alert. The phone’s Ring command reached the desktop and loaded its ringtone. Speaker output still needs confirmation |
| Android | The debug APK was installed on the physical phone and on an Android 15 emulator. All 144 Android unit tests passed. The neutral navigation dock was visually checked on the emulator. Notification permission denial was exercised in Preview 1 |
| Dmon | The Preview 1 widget manifest passed Dmon SDK validation, and the native `dmon plus` integration patch applied to the audited Dmon source tree. Dmon’s staging pipeline generated and verified development-key signatures for those packages and the Pacman database |

`tests/desktop-e2e.sh` starts two isolated session buses and daemon profiles to repeat desktop-to-desktop checks, including the new manual clipboard D-Bus call. Run it with the built frontend and patched daemon paths on a host where LAN discovery is available.

Remaining device checks include Android permission denial across supported Android versions, notification filtering with a locked phone, phone playback seeking and volume, reconnection after a network change, and large or interrupted phone transfers. Live theme changes, Dmon Pulse presentation, the file-manager action and the widget need a full Dmon session walkthrough. Screen sharing, webcam streaming, virtual gamepad, SwayFX remote input and cross-device theme synchronization are planned. Production performance and a full security review remain pending.

## Theme colours on the phone (Android 0.1.9, desktop 0.1.0-10)

The phone's "Match my PC" theme takes its colours from the Dmon theme on the paired PC. A unit test reads all 12 Dmon themes and requires 4.5:1 for text, secondary text, accent and error on every background the app uses. The desktop harness applies the same limit to its own surfaces; the lowest result is 4.88:1 (Clay). Views that Compose does not draw keep the built-in colours on Android 10 and older. On a real phone, a wrong stored theme was replaced by the PC's theme on connecting, three times out of three. Changing the PC theme while connected has not been tested on a real phone.
