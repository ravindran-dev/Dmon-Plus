// SPDX-License-Identifier: MIT
#include "desktop/mirror.h"

#include <QHostAddress>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>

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
            message = tr("Android tools could not start.");
            emit changed();
        }
    });
    connect(&scan, &QProcess::finished, this, [this](int code, QProcess::ExitStatus outcome) {
        scanTimeout.stop();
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
        message = tr("Mirror window launched.");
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
    scan.setStandardErrorFile(QProcess::nullDevice());
    pairing.setProcessChannelMode(QProcess::MergedChannels);
    mirror.setStandardOutputFile(QProcess::nullDevice());
    mirror.setStandardErrorFile(QProcess::nullDevice());
}

MirrorSession::~MirrorSession()
{
    for (auto *process : {&mirror, &pairing, &scan}) {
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
    targets.clear();
    const auto adb = QStandardPaths::findExecutable(QStringLiteral("adb"));
    const auto scrcpy = QStandardPaths::findExecutable(QStringLiteral("scrcpy"));
    if (adb.isEmpty() || scrcpy.isEmpty()) {
        message = tr("Install scrcpy and android-tools to mirror an Android device.");
        emit changed();
        return;
    }
    message = tr("Looking for Android devices…");
    scan.start(adb, {QStringLiteral("devices"), QStringLiteral("-l")});
    scanTimeout.start();
    emit changed();
}

void MirrorSession::readDevices()
{
    static const QRegularExpression columns(QStringLiteral("\\s+"));
    static const QRegularExpression usbSerial(QStringLiteral("^[A-Za-z0-9_-]{1,128}$"));
    static const QRegularExpression tlsSerial(QStringLiteral("^[A-Za-z0-9_.-]{1,220}\\._adb-tls-connect\\._tcp\\.?$"));
    const auto inventory = QString::fromUtf8(scan.readAllStandardOutput());
    bool needsApproval = false;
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
        if (tlsSerial.match(serial).hasMatch()) {
            transport = tr("Wireless debugging");
        } else if (serial.startsWith(QLatin1String("emulator-")) && usbSerial.match(serial).hasMatch()) {
            transport = tr("Local emulator");
        } else if (usbSerial.match(serial).hasMatch()) {
            transport = tr("USB");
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
            {QStringLiteral("name"), name.isEmpty() ? tr("Android device") : name}, {QStringLiteral("transport"), transport}});
    }
    message = !targets.isEmpty() ? tr("Choose the Android device you want to mirror.")
        : needsApproval ? tr("Unlock Android and approve this computer for USB debugging. Then refresh.")
        : tr("Connect an Android device over authorized USB or paired Wireless debugging, then refresh.");
    emit changed();
}

void MirrorSession::start(const QString &serial)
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
        mirror.start(scrcpy,
            {QStringLiteral("--serial"), serial, QStringLiteral("--no-control"), QStringLiteral("--no-audio"),
                QStringLiteral("--max-size=1920"), QStringLiteral("--max-fps=60"),
                QStringLiteral("--window-title"), tr("Dmon Plus · Phone mirror")});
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
