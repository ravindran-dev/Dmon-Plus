# KDE Connect desktop backend

Dmon Plus applies `kdeconnect-desktop.patch` to the KDE Connect 26.08.3 release. The matching upstream Git revision is `69ecd8e5cb07b37d49d696419049f3962d918057`. `packaging/PKGBUILD` pins the official KDE release tarball by SHA-256.

The package builds the original KDE daemon, libraries and compatibility applications with Dmon-specific changes. KDE's source notices and the applicable file-level licenses travel with the corresponding source. Distribute the upstream tarball and the Dmon Plus source archive containing the patch and package recipe with binary builds. [KDE Connect desktop source](https://invent.kde.org/network/kdeconnect-kde)
