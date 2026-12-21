# Dmon Plus

**Beyond your desktop.** Connect an Android phone to Dmon Linux over your local network. Dmon Plus uses a Qt Quick desktop app, a native Kotlin/Compose companion, and KDE Connect’s maintained LAN transport and paired-device protocol.

Install **Dmon Plus** and **Dmon Plus Core** together on Dmon Linux. Launch Dmon Plus from Dmon Hub or the app launcher, and open the Android companion. On either device, select the other device, request pairing, and compare the verification codes before approving. Enable each capability under the device’s permissions on both sides where required.

```sh
sudo pacman -U dmon-plus-core-0.1.0-1-x86_64.pkg.tar.zst dmon-plus-0.1.0-1-x86_64.pkg.tar.zst
systemctl --user start dmon-plusd.service
dmon-plus-cli doctor --json
```

`dmon-plus-core` is a compatible replacement for the Arch `kdeconnect` package. Pacman requests confirmation before replacing it. The backend retains the upstream profile and trusted-device database, so you can choose to unpair old peers individually. If the previous daemon was active, sign out and back in before starting the service. The packages built for testing require a compatible Arch/Dmon Qt and KDE Frameworks installation.

| Area | Available in 0.1 |
| --- | --- |
| Devices | LAN discovery, manual IP, pairing codes and fingerprints, remembered peers, battery, ping, unpairing |
| Sharing | Multiple files, Android share sheet, desktop drag and drop, opt-in clipboard, explicit link opening, mobile history and desktop receive history |
| Desktop | Qt Quick dashboard, Dmon theme reload, panel widget, file-manager action, progress for inbound transfers in Dmon Pulse |
| Optional plugins | Phone notifications, SMS through KDE Connect Messages, MPRIS media controls, ringing, and authorized Android folders through SSHFS |

Remote input is disabled in this desktop backend pending a SwayFX implementation with compositor authorization and lock-screen enforcement. Screen sharing, Camera Bridge, Gaming Hub controller and cross-device theme sharing are outside this build. See the verification report before deploying.

- [Building and signing](docs/build.md)
- [Dmon integration](docs/dmon-integration.md)
- [Security and privacy](docs/security.md)
- [Verification and current limits](docs/verification.md)
