// SPDX-License-Identifier: MIT
#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>
#include <QVariantList>

class MirrorSession final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList devices READ devices NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(bool refreshing READ refreshing NOTIFY changed)
    Q_PROPERTY(bool running READ running NOTIFY changed)

public:
    explicit MirrorSession(QObject *parent = nullptr);
    ~MirrorSession() override;
    QVariantList devices() const { return targets; }
    QString status() const { return message; }
    bool refreshing() const { return scan.state() != QProcess::NotRunning || pairing.state() != QProcess::NotRunning; }
    bool running() const { return mirror.state() != QProcess::NotRunning; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void pairWireless(const QString &endpoint, const QString &code);
    Q_INVOKABLE void start(const QString &serial);
    Q_INVOKABLE void stop();

signals:
    void changed();

private:
    void readDevices();
    QVariantList targets;
    QString message;
    QProcess scan;
    QProcess pairing;
    QProcess mirror;
    QTimer scanTimeout;
    QTimer pairingTimeout;
    QTimer stoppingTimeout;
};
