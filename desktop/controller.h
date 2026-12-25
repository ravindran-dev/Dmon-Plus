// SPDX-License-Identifier: MIT
#pragma once

#include "desktop/mirror.h"
#include <QFileSystemWatcher>
#include <QObject>
#include <QThreadPool>
#include <QTimer>
#include <QVariant>
#include <QUrl>

class Controller final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap snapshot READ snapshot NOTIFY devicesChanged)
    Q_PROPERTY(QVariantMap theme READ theme NOTIFY themeChanged)
    Q_PROPERTY(QVariantList transfers READ transfers NOTIFY transfersChanged)
    Q_PROPERTY(MirrorSession *mirror READ mirror CONSTANT)

    Q_CLASSINFO("D-Bus Interface", "org.dmon.Plus")

public:
    explicit Controller(QObject *parent = nullptr);
    ~Controller() override;
    QVariantMap snapshot() const { return current; }
    QVariantMap theme() const { return tokens; }
    QVariantList transfers() const { return history; }
    MirrorSession *mirror() { return &mirrorSession; }
    Q_INVOKABLE void action(const QString &verb, const QString &device = {}, const QStringList &args = {});
    Q_INVOKABLE void sendFiles(const QString &device, const QList<QUrl> &urls);
    Q_INVOKABLE void sendClipboard(const QString &device);
    Q_INVOKABLE void setDestination(const QString &device, const QUrl &folder);

public slots:
    // Called over D-Bus by a second launch, such as from the pairing notification.
    Q_SCRIPTABLE void showDevice(const QString &device) { emit deviceRequested(device); }

signals:
    void deviceRequested(const QString &device);
    void devicesChanged();
    void transfersChanged();
    void themeChanged();
    void activity(const QString &verb, const QString &device, const QVariant &payload, const QString &error);
    void notificationsChanged();
    void mediaChanged();
    void activeTransfersChanged();
    void smsChanged();
    void desktopMediaChanged();

private slots:
    void scheduleRefresh();
    void refresh();
    void watchFiles();
    void notificationUpdate();
    void refreshTransferHistory();
    void desktopPlayersChanged(const QString &name);

private:
    MirrorSession mirrorSession;
    QFileSystemWatcher watcher;
    QVariantMap tokens;
    QVariantMap current;
    QVariantList history;
    QThreadPool jobs;
    QTimer refreshTimer;
    QTimer desktopMediaTimer;
    QString tokenFile;
    bool refreshing = false;
    bool refreshAgain = false;
};
