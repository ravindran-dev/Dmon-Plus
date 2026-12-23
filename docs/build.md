# Build and package Dmon Plus

## Arch Linux

Use an Arch build host with `base-devel`, the package’s `makedepends`, and `cmake`/`ninja`. Run `packaging/build-arch.sh --cleanbuild` to build the split package. The frontend also builds independently with `cmake -S . -B build/frontend && cmake --build build/frontend`. Run `ctest --test-dir build/frontend --output-on-failure` for the CLI contract test.

`dmon-plus` includes the desktop app, `dmon-plus-cli`, the widget, and the Dmon SDK manifest. `dmon-plus-core` includes the KDE Connect-derived backend and a systemd user service. Session D-Bus can activate it when first requested. For autostart on sessions that start `graphical-session.target`, run `systemctl --user enable --now dmon-plusd.service`.

To return to stock KDE Connect, remove the two Dmon Plus packages and reinstall the Arch `kdeconnect` package. Device trust remains in the upstream credentials directory. Unpair individual devices before removal when you want to revoke authorization.

## Android

Set `JAVA_HOME` to JDK 21, the toolchain used for the Android build and test suite. Set `ANDROID_HOME` to a local Android SDK with platform 37. Run `android/build.sh debug` to build an installable debug APK and run the Android unit suite. `android/build.sh release` produces an unsigned release APK. Debug builds have a distinct package ID and use the host’s normal Gradle debug certificate.

Sign a release APK using the Android SDK tools and a release keystore kept outside Git and outside the build workspace. Store CI credentials in the release runner’s secret store. Pass the password directly through the signing environment.

```sh
zipalign -p -f 4 dist/dmon-plus-0.1.5-release-unsigned.apk dist/dmon-plus-aligned.apk
apksigner sign --ks "$DMON_PLUS_KEYSTORE" --ks-pass env:DMON_PLUS_KEYSTORE_PASSWORD \
  --out dist/dmon-plus-0.1.5.apk dist/dmon-plus-aligned.apk
apksigner verify --verbose --print-certs dist/dmon-plus-0.1.5.apk
```

Publish the corresponding source with binaries. `android/build.sh source` produces the full patched Android source. Include the KDE Connect desktop source tarball and the Dmon Plus package source tarball for Linux builds. Keep the upstream notices in each archive. [KDE Connect Android](https://invent.kde.org/network/kdeconnect-android) · [KDE Connect desktop](https://invent.kde.org/network/kdeconnect-kde)
