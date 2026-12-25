<div align="center">

<img src="branding/dmon-plus.svg" width="112" alt="Dmon Plus logo">

# Dmon Plus

**Beyond your desktop.** Connect your Android phone to Dmon Linux over your own network.

Send files both ways, share the clipboard, see and control your phone, and keep both screens in the same theme.

[Features](#features) · [Screenshots](#screenshots) · [Install](#install) · [Pair your phone](#pair-your-phone) · [Documentation](#documentation)

<img src="docs/images/hero.webp" alt="Dmon Plus on the desktop and on an Android phone">

</div>

## Features

| | |
| --- | --- |
| **Files** | Send several files at once, drag and drop on the desktop, or use Android's share sheet. The file picker shows previews, and received files open from either side. |
| **Command box** | Drop files, paste a link or type a command. Everything has a keyboard shortcut. |
| **Phone mirroring** | See and control your phone with the mouse and keyboard, over USB or Wi-Fi. Uses scrcpy. |
| **One theme** | The desktop app follows your Dmon theme, and **Match my PC** gives the phone the same colours. |
| **Messages and notifications** | Read phone notifications and SMS on the desktop. Contents stay hidden until you choose to show them. |
| **Media and sound** | Control music on either device, and the PC's volume from the phone. |
| **Everyday tools** | Clipboard, battery, ping, ring a lost phone, and browse the phone folders you allow. |
| **Dmon integration** | Panel widget, file manager action, transfer progress in Dmon Pulse, and a command-line client. |

**Private by design.** Devices talk directly over your local network, with no account and no cloud. You compare a code before pairing, and files, clipboard, messages and notifications stay off until you allow them.

## Screenshots

### The same theme on both screens

| Dmon Frost | Dmon Cyberpunk | Dmon Clay |
| :---: | :---: | :---: |
| <img src="docs/images/theme-frost.webp" alt="Desktop and phone in the light Frost theme"> | <img src="docs/images/theme-cyberpunk.webp" alt="Desktop and phone in the purple Cyberpunk theme"> | <img src="docs/images/theme-clay.webp" alt="Desktop and phone in the warm Clay theme"> |

### Desktop

| Choose files with previews | Transfers |
| :---: | :---: |
| <img src="docs/images/desktop-picker.webp" alt="File picker showing a preview of a picture"> | <img src="docs/images/desktop-transfers.webp" alt="Transfers page with a file being sent"> |
| **Phone mirroring** | **Media** |
| <img src="docs/images/desktop-mirror.webp" alt="Mirroring page with a phone on USB and Wi-Fi"> | <img src="docs/images/desktop-media.webp" alt="Media page with playback controls"> |

### Android

| Home | Transfers | Sidebar | Menu |
| :---: | :---: | :---: | :---: |
| <img src="docs/images/phone-home.webp" width="220" alt="Phone home page"> | <img src="docs/images/phone-transfers.webp" width="220" alt="Phone transfer history"> | <img src="docs/images/phone-sidebar.webp" width="220" alt="Phone sidebar"> | <img src="docs/images/phone-menu.webp" width="220" alt="Phone menu"> |

<sub>Screenshots use sample devices and files.</sub>

## Install

There are no published downloads yet, so build the packages first with the [build guide](docs/build.md).

**On Dmon Linux**, install both packages together:

```sh
sudo pacman -U dmon-plus-core-0.1.0-11-x86_64.pkg.tar.zst dmon-plus-0.1.0-11-x86_64.pkg.tar.zst
systemctl --user restart dmon-plusd.service
dmon-plus-cli doctor --json
```

`dmon-plus-core` replaces Arch's `kdeconnect` package, and pacman asks before doing so. Devices you already paired are kept. If KDE Connect was running, sign out and back in first.

**On Android**, install the APK you built, for example with `adb install -r dist/dmon-plus-0.1.9-debug.apk`.

## Pair your phone

1. Connect both devices to the same network and open Dmon Plus on each.
2. Choose the other device and request pairing.
3. Check that both screens show the same code, then accept.
4. Turn on what you want to share in **Settings** on the PC and **Plugin settings** on the phone. Some features need both.

### Mirror your phone

Install `scrcpy` and `android-tools`, then open **Mirror** on the desktop.

- **With a cable:** allow USB debugging on the phone and choose it. **Use without cable** then switches to Wi-Fi.
- **Without a cable:** turn on Wireless debugging on the phone and choose **Pair with a code**.

Android turns Wireless debugging off after a restart or when the phone leaves the network. See the [scrcpy connection guide](https://github.com/Genymobile/scrcpy/blob/master/doc/connection.md) and [Android's debugging guide](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi).

## How it is built

| Part | Made with |
| --- | --- |
| Desktop app | C++ and Qt Quick, in `desktop/` and `core/` |
| Service | KDE Connect with the patch in `plugins/` |
| Android app | Kotlin and Jetpack Compose, as a patch on KDE Connect in `android/` |
| Command line and panel | `cli/` and `widgets/` |

Still planned: screen sharing over Dmon pairing, Camera Bridge and the Gaming Hub controller.

## Documentation

- [Building and signing](docs/build.md)
- [Dmon integration](docs/dmon-integration.md)
- [Security and privacy](docs/security.md)
- [Verification and current limits](docs/verification.md)

## Credits and licence

Dmon Plus is built on [KDE Connect](https://kdeconnect.kde.org/), and mirroring uses [scrcpy](https://github.com/Genymobile/scrcpy). It is not an official KDE project.

The Dmon Plus app is under the [MIT licence](LICENSE). The service and the Android app keep KDE Connect's GPL-2.0-only or GPL-3.0-only licence.
