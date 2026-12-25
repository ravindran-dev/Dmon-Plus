# Dmon Plus

**Beyond your desktop.** Connect an Android phone to Dmon Linux over your local network. Dmon Plus uses a Qt Quick desktop app, a native Kotlin/Compose companion, and KDE Connect’s maintained LAN transport and paired-device protocol.

Install **Dmon Plus** and **Dmon Plus Core** together on Dmon Linux. Launch Dmon Plus from Dmon Hub or the app launcher, and open the Android companion. On either device, select the other device, request pairing, and compare the verification codes before approving. Enable each capability under the device’s permissions on both sides where required.

```sh
sudo pacman -U dmon-plus-core-0.1.0-10-x86_64.pkg.tar.zst dmon-plus-0.1.0-10-x86_64.pkg.tar.zst
systemctl --user start dmon-plusd.service
dmon-plus-cli doctor --json
```

`dmon-plus-core` is a compatible replacement for the Arch `kdeconnect` package. Pacman requests confirmation before replacing it. The backend retains the upstream profile and trusted-device database, so you can choose to unpair old peers individually. If the previous daemon was active, sign out and back in before starting the service. The packages built for testing require a compatible Arch/Dmon Qt and KDE Frameworks installation.

| Area | Available in 0.1 |
| --- | --- |
| Devices | LAN discovery, manual IP, pairing codes and fingerprints, remembered peers, battery, ping, unpairing |
| Sharing | Multiple files, Android share sheet, desktop drag and drop, opt-in clipboard, transfer history, cancellable desktop uploads, and save receipts for phone-to-desktop transfers between updated Dmon Plus clients |
| Desktop | Qt Quick command box (files, links and commands, with keyboard shortcuts), activity timeline, Transfers, Messages, Notifications, Media and Settings pages, live Dmon theme reload that a paired phone can follow, panel widget, file-manager action and Dmon Pulse transfer progress |
| Optional tools and plugins | Phone mirroring with scrcpy, phone notifications with inline actions when supported, SMS, MPRIS playback, desktop volume from the phone, ringing and authorized Android folders through SSHFS |

To receive a file, choose your phone in the desktop app, open **Transfers**, and enable file sharing. The receive card shows the destination and opens it directly. On Android, tap **Send files** or choose **Dmon Plus** from the system share sheet. An updated Dmon Plus desktop confirms a transfer after saving it.

For phone mirroring, install `scrcpy` and `android-tools`, then open **Mirror** on the desktop. Over USB, authorize debugging on the phone and choose it. **Use without cable** then turns on Android's Wireless debugging, after which the phone is found over Wi-Fi by itself. To skip the cable, turn on Wireless debugging on the phone and select **Pair with a code**. The mouse and keyboard control the phone unless you turn that off under **Options**. Android turns Wireless debugging off after a restart or when the phone leaves the network. [scrcpy connection guide](https://github.com/Genymobile/scrcpy/blob/master/doc/connection.md) · [Android debugging authorization](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi)

Native screen sharing over Dmon pairing, Camera Bridge, and the Gaming Hub controller remain planned. See the verification report for tested configurations.

- [Building and signing](docs/build.md)
- [Dmon integration](docs/dmon-integration.md)
- [Security and privacy](docs/security.md)
- [Verification and current limits](docs/verification.md)
