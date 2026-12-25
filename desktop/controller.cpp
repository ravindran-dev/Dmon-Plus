// SPDX-License-Identifier: MIT
#include "desktop/controller.h"
#include "core/backend.h"

#include <QClipboard>
#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QDesktopServices>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QFutureWatcher>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QMimeData>
#include <QMimeDatabase>
#include <QSet>
#include <QStandardPaths>
#include <QStyleHints>
#include <QtConcurrentRun>
#include <QUrl>

Controller::Controller(QObject *parent) : QObject(parent)
{
    jobs.setMaxThreadCount(1);
    tokenFile = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/dmon/theme/tokens.json");
    connect(&watcher, &QFileSystemWatcher::fileChanged, this, &Controller::watchFiles);
    connect(&watcher, &QFileSystemWatcher::directoryChanged, this, &Controller::watchFiles);
    watchFiles();

    refreshTimer.setInterval(100);
    refreshTimer.setSingleShot(true);
    connect(&refreshTimer, &QTimer::timeout, this, &Controller::refresh);
    auto bus = QDBusConnection::sessionBus();
    auto *service = new QDBusServiceWatcher(Plus::Service, bus, QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(service, &QDBusServiceWatcher::serviceOwnerChanged, this, &Controller::scheduleRefresh);
    for (const auto &signal : {"deviceListChanged", "pairingRequestsChanged", "announcedNameChanged"}) {
        bus.connect(Plus::Service, Plus::Root, Plus::Daemon, QString::fromLatin1(signal), this, SLOT(scheduleRefresh()));
    }
    for (const auto &signal : {"reachableChanged", "pairStateChanged", "pluginsChanged", "nameChanged", "linksChanged"}) {
        bus.connect(Plus::Service, {}, Plus::Device, QString::fromLatin1(signal), this, SLOT(scheduleRefresh()));
    }
    bus.connect(Plus::Service, {}, Plus::Device + QStringLiteral(".battery"), QStringLiteral("refreshed"), this, SLOT(scheduleRefresh()));
    bus.connect(Plus::Service, {}, Plus::Device + QStringLiteral(".connectivity_report"), QStringLiteral("refreshed"), this, SLOT(scheduleRefresh()));
    for (const auto &signal : {"notificationPosted", "notificationRemoved", "notificationUpdated", "allNotificationsRemoved"}) {
        bus.connect(Plus::Service, {}, Plus::Device + QStringLiteral(".notifications"), QString::fromLatin1(signal), this, SLOT(notificationUpdate()));
    }
    bus.connect(Plus::Service, {}, Plus::Device + QStringLiteral(".mprisremote"), QStringLiteral("propertiesChanged"), this, SIGNAL(mediaChanged()));
    bus.connect(Plus::Service, {}, Plus::Device + QStringLiteral(".share"), QStringLiteral("transfersChanged"), this, SIGNAL(activeTransfersChanged()));
    for (const auto &signal : {"conversationCreated", "conversationUpdated", "conversationRemoved", "conversationLoaded"}) {
        bus.connect(Plus::Service, {}, Plus::Device + QStringLiteral(".conversations"), QString::fromLatin1(signal), this, SIGNAL(smsChanged()));
    }
    desktopMediaTimer.setSingleShot(true);
    desktopMediaTimer.setInterval(130);
    connect(&desktopMediaTimer, &QTimer::timeout, this, &Controller::desktopMediaChanged);
    bus.connect(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"), QStringLiteral("org.freedesktop.DBus"),
        QStringLiteral("NameOwnerChanged"), this, SLOT(desktopPlayersChanged(QString)));
    bus.connect({}, QStringLiteral("/org/mpris/MediaPlayer2"), QStringLiteral("org.freedesktop.DBus.Properties"),
        QStringLiteral("PropertiesChanged"), &desktopMediaTimer, SLOT(start()));
    refresh();
}

Controller::~Controller() { jobs.waitForDone(); }

void Controller::watchFiles()
{
    for (const auto &path : {tokenFile, Plus::transferHistory()}) {
        if (QFileInfo::exists(path) && !watcher.files().contains(path)) {
            watcher.addPath(path);
        }
        auto directory = QFileInfo(path).dir();
        while (!directory.exists() && directory.cdUp()) {}
        const auto parent = directory.absolutePath();
        if (!watcher.directories().contains(parent)) {
            watcher.addPath(parent);
        }
    }
    QFile file(tokenFile);
    const auto next = file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.read(128 * 1024)).toVariant().toMap() : QVariantMap{};
    if (tokens != next) {
        tokens = next;
        emit themeChanged();
    }
    refreshTransferHistory();
}

void Controller::refreshTransferHistory()
{
    const auto next = Plus::Backend{}.perform(QStringLiteral("transfers"), {}, {}).data.toList();
    if (history != next) {
        history = next;
        emit transfersChanged();
    }
}

void Controller::scheduleRefresh()
{
    if (!refreshTimer.isActive()) {
        refreshTimer.start();
    }
}

void Controller::notificationUpdate() { emit notificationsChanged(); }

void Controller::desktopPlayersChanged(const QString &name)
{
    if (name.startsWith(QStringLiteral("org.mpris.MediaPlayer2."))) {
        desktopMediaTimer.start();
    }
}

void Controller::refresh()
{
    if (refreshing) {
        refreshAgain = true;
        return;
    }
    refreshing = true;
    auto *pending = new QFutureWatcher<Plus::Reply>(this);
    connect(pending, &QFutureWatcher<Plus::Reply>::finished, this, [this, pending] {
        const auto answer = pending->result();
        auto updated = answer.data.toMap();
        updated.insert(QStringLiteral("error"), answer.error);
        if (updated != current) {
            current = updated;
            emit devicesChanged();
        }
        pending->deleteLater();
        refreshing = false;
        if (refreshAgain) {
            refreshAgain = false;
            scheduleRefresh();
        }
    });
    pending->setFuture(QtConcurrent::run(&jobs, [] { return Plus::Backend{}.devices(); }));
}

void Controller::action(const QString &verb, const QString &device, const QStringList &args)
{
    auto *pending = new QFutureWatcher<Plus::Reply>(this);
    connect(pending, &QFutureWatcher<Plus::Reply>::finished, this, [this, pending, verb, device] {
        const auto reply = pending->result();
        if (reply && (verb == QStringLiteral("browse") || verb == QStringLiteral("open-destination"))) {
            const auto mount = reply.data.toString();
            if (!QDesktopServices::openUrl(QUrl::fromLocalFile(mount))) {
                emit activity(verb, device, {}, QStringLiteral("Could not open the mounted folders."));
                pending->deleteLater();
                return;
            }
        }
        if (reply && verb == QStringLiteral("received-file")) {
            const QFileInfo file(reply.data.toString());
            const auto type = QMimeDatabase().mimeTypeForFile(file);
            // A file from another device must not run just because it was opened.
            const bool runs = file.isExecutable() || type.inherits(QStringLiteral("application/x-executable"))
                || type.inherits(QStringLiteral("application/x-desktop")) || type.inherits(QStringLiteral("application/x-shellscript"));
            const bool opened = QDesktopServices::openUrl(QUrl::fromLocalFile(runs ? file.path() : file.filePath()));
            emit activity(verb, device, runs, opened ? QString() : QStringLiteral("No app could open this file."));
            pending->deleteLater();
            return;
        }
        emit activity(verb, device, reply.data, reply.error);
        pending->deleteLater();
        if (verb == QStringLiteral("discover") || verb == QStringLiteral("address") || verb == QStringLiteral("pair")
            || verb == QStringLiteral("unpair") || verb == QStringLiteral("accept") || verb == QStringLiteral("reject")) {
            scheduleRefresh();
        }
    });
    pending->setFuture(QtConcurrent::run(&jobs, [verb, device, args] { return Plus::Backend{}.perform(verb, device, args); }));
}

void Controller::sendFiles(const QString &device, const QList<QUrl> &urls)
{
    QStringList files;
    for (const auto &url : urls) {
        files.push_back(url.toString());
    }
    action(QStringLiteral("send"), device, files);
}

void Controller::sendClipboard(const QString &device)
{
    const auto *mime = QGuiApplication::clipboard()->mimeData();
    if (!mime || !mime->hasText() || mime->hasFormat(QStringLiteral("x-kde-passwordManagerHint"))) {
        emit activity(QStringLiteral("clipboard"), device, {}, QStringLiteral("There is no shareable clipboard text."));
        return;
    }
    action(QStringLiteral("clipboard"), device, {mime->text()});
}

void Controller::setDestination(const QString &device, const QUrl &folder)
{
    action(QStringLiteral("destination"), device, {folder.toLocalFile()});
}
