// SPDX-License-Identifier: MIT
#pragma once

#include <QMap>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

class MirrorSession final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList devices READ devices NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(bool refreshing READ refreshing NOTIFY changed)
    Q_PROPERTY(bool running READ running NOTIFY changed)
    Q_PROPERTY(bool controlling READ controlling NOTIFY changed)
    Q_PROPERTY(bool waiting READ waiting NOTIFY changed)

public:
    explicit MirrorSession(QObject *parent = nullptr);
    ~MirrorSession() override;
    QVariantList devices() const { return targets; }
    QString status() const { return message; }
    bool refreshing() const { return scanning || pairing.state() != QProcess::NotRunning; }
    bool running() const { return mirror.state() != QProcess::NotRunning; }
    bool controlling() const { return running() && control; }
    bool waiting() const { return !wirelessPhone.isEmpty(); }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void pairWireless(const QString &endpoint, const QString &code);
    // Options: control, sound and screenOff.
    Q_INVOKABLE void start(const QString &serial, const QVariantMap &options = {});
    // Turns on Wireless debugging over the cable, so that the cable is no longer needed.
    Q_INVOKABLE void goWireless(const QString &serial);
    Q_INVOKABLE void press(const QString &key);
    Q_INVOKABLE void stop();

signals:
    void changed();

private:
    enum class Step { Services, Connect, Devices };
    void advance();
    void run(Step next, const QStringList &args);
    void readDevices();
    void probed();
    void stopWaiting(const QString &text);
    QStringList knownPhones() const;
    void remember(const QString &phone);
    Step step = Step::Services;
    QStringList connections;
    // Addresses of known phones offering Wireless debugging, and the phone behind each.
    QMap<QString, QString> addresses;
    QString active;
    QString wirelessPhone;
    QString note;
    bool scanning = false;
    bool control = false;
    int probes = 0;
    QProcess probe;
    QTimer probeTimer;
    QVariantList targets;
    QString message;
    QProcess scan;
    QProcess pairing;
    QProcess mirror;
    QTimer scanTimeout;
    QTimer pairingTimeout;
    QTimer stoppingTimeout;
};
