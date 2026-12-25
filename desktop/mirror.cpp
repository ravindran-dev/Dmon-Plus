// SPDX-License-Identifier: MIT
#include "desktop/mirror.h"

#include <QHostAddress>
#include <QMap>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>
#include <utility>

namespace {
// How Android names a phone's Wireless debugging service: adb-SERIAL-RANDOM.
const QRegularExpression ServiceName(QStringLiteral("^adb-([A-Za-z0-9_.]{1,128})-[A-Za-z0-9]{1,32}$"));
const QString Service = QStringLiteral("_adb-tls-connect._tcp");
const QString WindowTitle = QStringLiteral("Dmon Plus · Phone mirror");

struct Nearby {
    QString service;
    QString phone;
    QString address;
};

// Phones offering Wireless debugging on this network.
QList<Nearby> phonesNearby(const QByteArray &listing)
{
    QList<Nearby> phones;
    for (const auto &line : QString::fromUtf8(listing).split(QLatin1Char('\n'))) {
        const auto fields = line.split(QLatin1Char('\t'), Qt::SkipEmptyParts);
        if (fields.size() < 3 || !fields[1].trimmed().startsWith(Service)) {
            continue;
        }
        const auto match = ServiceName.match(fields[0].trimmed());
        if (match.hasMatch()) {
            phones.push_back({match.captured(0) + QLatin1Char('.') + Service, match.captured(1), fields[2].trimmed()});
        }
    }
    return phones;
}

bool offers(const QString &scrcpy, const QByteArray &option)
{
    QProcess help;
    help.start(scrcpy, {QStringLiteral("--help")});
    return help.waitForFinished(1500) && help.readAllStandardOutput().contains(option);
}
}

MirrorSession::MirrorSession(QObject *parent)
    : QObject(parent)
{
    scanTimeout.setSingleShot(true);
    scanTimeout.setInterval(6000);
    pairingTimeout.setSingleShot(true);
    pairingTimeout.setInterval(15000);
    stoppingTimeout.setSingleShot(true);
    stoppingTimeout.setInterval(1500);
    connect(&scanTimeout, &QTimer::timeout, &scan, &QProcess::kill);
    connect(&pairingTimeout, &QTimer::timeout, &pairing, &QProcess::kill);
    connect(&stoppingTimeout, &QTimer::timeout, &mirror, &QProcess::kill);
    connect(&scan, &QProcess::stateChanged, this, &MirrorSession::changed);
    connect(&pairing, &QProcess::stateChanged, this, &MirrorSession::changed);
    connect(&pairing, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            pairingTimeout.stop();
            message = tr("Android tools could not start.");
            emit changed();
        }
    });
    connect(&pairing, &QProcess::finished, this, [this](int code, QProcess::ExitStatus outcome) {
        pairingTimeout.stop();
        const auto reply = pairing.readAll();
        if (code == 0 && outcome == QProcess::NormalExit && reply.contains("Successfully paired")) {
            refresh();
        } else {
            message = tr("Wireless pairing did not complete. Check the address and code on Android.");
            emit changed();
        }
    });
    connect(&scan, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            scanTimeout.stop();
            scanning = false;
            message = tr("Android tools could not start.");
            emit changed();
        }
    });
    connect(&scan, &QProcess::finished, this, [this](int code, QProcess::ExitStatus outcome) {
        scanTimeout.stop();
        if (step != Step::Devices) {
            // Finding phones on Wi-Fi is optional. Phones on a cable still work when it fails.
            advance();
            return;
        }
        scanning = false;
        if (code == 0 && outcome == QProcess::NormalExit) {
            readDevices();
        } else {
            targets.clear();
            message = tr("Could not list Android devices. Try refreshing.");
            emit changed();
        }
    });
    connect(&mirror, &QProcess::stateChanged, this, &MirrorSession::changed);
    connect(&mirror, &QProcess::started, this, [this] {
        message = control ? tr("Your phone is open in its own window. Right-click goes back and middle-click goes home.")
            : tr("Your phone is open in its own window. Control is off.");
        emit changed();
    });
    connect(&mirror, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            message = tr("Could not launch scrcpy.");
            emit changed();
        }
    });
    connect(&mirror, &QProcess::finished, this, [this](int code, QProcess::ExitStatus outcome) {
        const bool stopped = stoppingTimeout.isActive();
        stoppingTimeout.stop();
        message = stopped || (code == 0 && outcome == QProcess::NormalExit)
            ? tr("Mirror closed.") : tr("Mirror ended. Check the Android connection and try again.");
        emit changed();
    });
    probeTimer.setInterval(2000);
    connect(&probeTimer, &QTimer::timeout, this, [this] {
        if (++probes > 25) {
            probe.kill();
            stopWaiting(tr("Wireless debugging did not start. Check that your phone is on the same Wi-Fi as this PC, then try again."));
        } else if (probe.state() == QProcess::NotRunning) {
            probe.start(QStandardPaths::findExecutable(QStringLiteral("adb")), {QStringLiteral("mdns"), QStringLiteral("services")});
        }
    });
    connect(&probe, &QProcess::finished, this, &MirrorSession::probed);
    probe.setStandardErrorFile(QProcess::nullDevice());
    scan.setStandardErrorFile(QProcess::nullDevice());
    pairing.setProcessChannelMode(QProcess::MergedChannels);
    mirror.setStandardOutputFile(QProcess::nullDevice());
    mirror.setStandardErrorFile(QProcess::nullDevice());
}

MirrorSession::~MirrorSession()
{
    for (auto *process : {&mirror, &pairing, &scan, &probe}) {
        if (process->state() != QProcess::NotRunning) {
            process->kill();
            process->waitForFinished(1000);
        }
    }
}

void MirrorSession::pairWireless(const QString &endpoint, const QString &code)
{
    if (refreshing() || running()) {
        return;
    }
    static const QRegularExpression pairingCode(QStringLiteral("^[0-9]{6}$"));
    const auto target = QUrl(QStringLiteral("adb://") + endpoint, QUrl::StrictMode);
    const auto adb = QStandardPaths::findExecutable(QStringLiteral("adb"));
    QHostAddress address;
    if (adb.isEmpty()) {
        message = tr("Install android-tools to pair over Wireless debugging.");
    } else if (!target.isValid() || !address.setAddress(target.host()) || address.isNull() || address.isMulticast()
               || address.isBroadcast() || target.port() <= 0 || !target.userInfo().isEmpty() || !target.path().isEmpty()
               || target.hasQuery() || target.hasFragment() || !pairingCode.match(code).hasMatch()) {
        message = tr("Enter the IP address, port and six-digit code shown on Android.");
    } else {
        message = tr("Pairing with Android…");
        pairing.start(adb, {QStringLiteral("pair"), target.authority()});
        pairing.write(code.toLatin1() + '\n');
        pairing.closeWriteChannel();
        pairingTimeout.start();
    }
    emit changed();
}

void MirrorSession::refresh()
{
    if (refreshing() || running()) {
        return;
    }
    const auto adb = QStandardPaths::findExecutable(QStringLiteral("adb"));
    const auto scrcpy = QStandardPaths::findExecutable(QStringLiteral("scrcpy"));
    if (adb.isEmpty() || scrcpy.isEmpty()) {
        targets.clear();
        message = tr("Install scrcpy and android-tools to mirror an Android device.");
        emit changed();
        return;
    }
    message = tr("Looking for your phone…");
    scanning = true;
    connections.clear();
    addresses.clear();
    run(Step::Services, {QStringLiteral("mdns"), QStringLiteral("services")});
    emit changed();
}

void MirrorSession::run(Step next, const QStringList &args)
{
    step = next;
    scan.start(QStandardPaths::findExecutable(QStringLiteral("adb")), args);
    scanTimeout.start();
}

void MirrorSession::advance()
{
    if (step == Step::Services) {
        // Only phones that already trust this computer. Others on the network are left alone.
        const auto known = knownPhones();
        const auto nearby = phonesNearby(scan.readAllStandardOutput());
        for (const auto &phone : nearby) {
            if (known.contains(phone.phone)) {
                addresses.insert(phone.address, phone.phone);
                connections << phone.service << phone.address;
            }
        }
    } else if (scan.readAllStandardOutput().contains("connected to") && !connections.isEmpty() && addresses.contains(connections.constFirst())) {
        // The name worked. Its address is only for when adb cannot find the name.
        connections.removeFirst();
    }
    if (connections.isEmpty()) {
        run(Step::Devices, {QStringLiteral("devices"), QStringLiteral("-l")});
    } else {
        run(Step::Connect, {QStringLiteral("connect"), connections.takeFirst()});
    }
}

QStringList MirrorSession::knownPhones() const { return QSettings().value(QStringLiteral("mirror/phones")).toStringList(); }

void MirrorSession::remember(const QString &phone)
{
    auto known = knownPhones();
    if (!known.contains(phone)) {
        known.push_back(phone);
        QSettings().setValue(QStringLiteral("mirror/phones"), known);
    }
}

void MirrorSession::goWireless(const QString &serial)
{
    const bool known = std::any_of(targets.cbegin(), targets.cend(), [&serial](const QVariant &target) {
        const auto entry = target.toMap();
        return entry.value(QStringLiteral("serial")).toString() == serial && entry.value(QStringLiteral("cable")).toBool();
    });
    const auto adb = QStandardPaths::findExecutable(QStringLiteral("adb"));
    if (!known || adb.isEmpty() || waiting()) {
        return;
    }
    wirelessPhone = serial;
    probes = 0;
    message = tr("Unlock your phone. If it asks to allow wireless debugging on this network, tap Allow.");
    QProcess::startDetached(adb, {QStringLiteral("-s"), serial, QStringLiteral("shell"), QStringLiteral("settings"), QStringLiteral("put"),
        QStringLiteral("global"), QStringLiteral("adb_wifi_enabled"), QStringLiteral("1")});
    probeTimer.start();
    emit changed();
}

void MirrorSession::probed()
{
    const auto nearby = phonesNearby(probe.readAllStandardOutput());
    if (!waiting() || std::none_of(nearby.cbegin(), nearby.cend(), [this](const Nearby &phone) { return phone.phone == wirelessPhone; })) {
        return;
    }
    note = tr("Your phone is ready on Wi-Fi. You can unplug the cable.");
    stopWaiting(note);
    refresh();
}

void MirrorSession::stopWaiting(const QString &text)
{
    probeTimer.stop();
    wirelessPhone.clear();
    message = text;
    emit changed();
}

void MirrorSession::press(const QString &key)
{
    static const QMap<QString, int> keys{{QStringLiteral("home"), 3}, {QStringLiteral("back"), 4}, {QStringLiteral("louder"), 24},
        {QStringLiteral("quieter"), 25}, {QStringLiteral("power"), 26}, {QStringLiteral("recents"), 187}};
    const auto adb = QStandardPaths::findExecutable(QStringLiteral("adb"));
    if (controlling() && keys.contains(key) && !adb.isEmpty()) {
        QProcess::startDetached(adb, {QStringLiteral("-s"), active, QStringLiteral("shell"), QStringLiteral("input"),
            QStringLiteral("keyevent"), QString::number(keys.value(key))});
    }
}

void MirrorSession::readDevices()
{
    static const QRegularExpression columns(QStringLiteral("\\s+"));
    static const QRegularExpression usbSerial(QStringLiteral("^[A-Za-z0-9_-]{1,128}$"));
    static const QRegularExpression tlsSerial(QStringLiteral("^[A-Za-z0-9_.-]{1,220}\\._adb-tls-connect\\._tcp\\.?$"));
    const auto inventory = QString::fromUtf8(scan.readAllStandardOutput());
    bool needsApproval = false;
    targets.clear();
    QStringList wireless;
    for (const auto &line : inventory.split(QLatin1Char('\n'))) {
        const auto fields = line.split(columns, Qt::SkipEmptyParts);
        if (fields.size() < 2) {
            continue;
        }
        if (fields[1] == QLatin1String("unauthorized")) {
            needsApproval = true;
            continue;
        }
        if (fields[1] != QLatin1String("device")) {
            continue;
        }
        const auto &serial = fields[0];
        QString transport;
        QString phone = serial;
        bool cable = false;
        if (tlsSerial.match(serial).hasMatch()) {
            transport = tr("Wi-Fi");
            phone = ServiceName.match(serial.section(QLatin1Char('.') + Service, 0, 0)).captured(1);
            wireless.push_back(phone);
            if (!phone.isEmpty()) {
                remember(phone);
            }
        } else if (addresses.contains(serial)) {
            transport = tr("Wi-Fi");
            phone = addresses.value(serial);
            wireless.push_back(phone);
        } else if (serial.startsWith(QLatin1String("emulator-")) && usbSerial.match(serial).hasMatch()) {
            transport = tr("Local emulator");
        } else if (usbSerial.match(serial).hasMatch()) {
            transport = tr("USB cable");
            cable = true;
            remember(serial);
        } else {
            // Ignore legacy ADB TCP connections identified by a host and port.
            continue;
        }
        QString name;
        for (const auto &field : fields) {
            if (field.startsWith(QLatin1String("model:"))) {
                name = field.mid(6).replace(QLatin1Char('_'), QLatin1Char(' '));
                break;
            }
        }
        targets.append(QVariantMap{{QStringLiteral("serial"), serial},
            {QStringLiteral("name"), name.isEmpty() ? tr("Android device") : name}, {QStringLiteral("transport"), transport},
            {QStringLiteral("phone"), phone}, {QStringLiteral("cable"), cable}});
    }
    for (auto &target : targets) {
        auto entry = target.toMap();
        entry.insert(QStringLiteral("canGoWireless"), entry.value(QStringLiteral("cable")).toBool() && !wireless.contains(entry.value(QStringLiteral("phone")).toString()));
        target = entry;
    }
    const auto ready = std::exchange(note, QString());
    message = !ready.isEmpty() ? ready : !targets.isEmpty() ? QString()
        : needsApproval ? tr("Unlock Android and approve this computer for USB debugging. Then refresh.")
        : tr("No phone found. Plug it in with USB debugging on, or turn on Wireless debugging in its Developer options.");
    emit changed();
}

void MirrorSession::start(const QString &serial, const QVariantMap &options)
{
    if (running() || refreshing()) {
        return;
    }
    for (const auto &target : targets) {
        if (target.toMap().value(QStringLiteral("serial")).toString() != serial) {
            continue;
        }
        const auto scrcpy = QStandardPaths::findExecutable(QStringLiteral("scrcpy"));
        if (scrcpy.isEmpty()) {
            refresh();
            return;
        }
        message = tr("Starting phone mirror…");
        auto environment = QProcessEnvironment::systemEnvironment();
        if (!environment.value(QStringLiteral("WAYLAND_DISPLAY")).isEmpty()
            && !environment.contains(QStringLiteral("SDL_VIDEO_DRIVER"))
            && !environment.contains(QStringLiteral("SDL_VIDEODRIVER"))) {
            environment.insert(QStringLiteral("SDL_VIDEO_DRIVER"), QStringLiteral("wayland,x11"));
        }
        mirror.setProcessEnvironment(environment);
        active = serial;
        control = options.value(QStringLiteral("control")).toBool();
        QStringList args{QStringLiteral("--serial"), serial, QStringLiteral("--max-size=1920"), QStringLiteral("--max-fps=60"),
            QStringLiteral("--window-title"), WindowTitle};
        if (control) {
            // Clipboards stay separate. Dmon Plus shares them only when asked to.
            args << QStringLiteral("--stay-awake") << QStringLiteral("--no-clipboard-autosync");
            if (options.value(QStringLiteral("screenOff")).toBool()) {
                args << QStringLiteral("--turn-screen-off");
            }
        } else {
            args << QStringLiteral("--no-control");
        }
        if (!options.value(QStringLiteral("sound")).toBool()) {
            args << QStringLiteral("--no-audio");
        }
        // A tiled window has the wrong shape for a phone. It should get black bars, not a stretched picture.
        if (offers(scrcpy, "--no-window-aspect-ratio-lock")) {
            args << QStringLiteral("--no-window-aspect-ratio-lock");
        }
        const auto swaymsg = QStandardPaths::findExecutable(QStringLiteral("swaymsg"));
        if (!swaymsg.isEmpty() && environment.contains(QStringLiteral("SWAYSOCK"))) {
            QProcess::execute(swaymsg, {QStringLiteral("-q"), QStringLiteral("for_window [title=\"^%1$\"] floating enable").arg(WindowTitle)});
        }
        mirror.start(scrcpy, args);
        emit changed();
        return;
    }
}

void MirrorSession::stop()
{
    if (running()) {
        stoppingTimeout.start();
        mirror.terminate();
    }
}
