// SPDX-License-Identifier: MIT
#include "core/media.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVariant>
#include <QUrl>

namespace Plus {
namespace {
const auto playerPath = QStringLiteral("/org/mpris/MediaPlayer2");
const auto mpris = QStringLiteral("org.mpris.MediaPlayer2");
const auto player = mpris + QStringLiteral(".Player");
const auto props = QStringLiteral("org.freedesktop.DBus.Properties");

Reply call(const QString &service, const QString &interface, const QString &method, const QVariantList &args = {})
{
    auto message = QDBusMessage::createMethodCall(service, playerPath, interface, method);
    message.setArguments(args);
    const auto reply = QDBusConnection::sessionBus().call(message, QDBus::Block, 1000);
    if (reply.type() == QDBusMessage::ErrorMessage) {
        return {{}, reply.errorMessage()};
    }
    return {reply.arguments().value(0), {}};
}

QVariantMap properties(const QString &name, const QString &interface)
{
    return qdbus_cast<QVariantMap>(call(name, props, QStringLiteral("GetAll"), {interface}).data);
}
}

Reply desktopMedia(const QStringList &args)
{
    auto *interface = QDBusConnection::sessionBus().interface();
    if (!interface) {
        return {{}, QStringLiteral("The desktop media session is unavailable.")};
    }
    QVariantList players;
    QStringList ids;
    for (const auto &service : interface->registeredServiceNames().value()) {
        if (!service.startsWith(mpris + QLatin1Char('.')) || service.contains(QStringLiteral("kdeconnect"), Qt::CaseInsensitive)) {
            continue;
        }
        const auto identity = properties(service, mpris).value(QStringLiteral("Identity"), service.mid(mpris.size() + 1));
        players.push_back(QVariantMap{{"id", service}, {"name", identity}});
        ids.push_back(service);
    }
    const auto requested = args.value(1);
    const auto selected = ids.contains(requested) ? requested : ids.value(0);
    if (args.isEmpty() || args.value(0) == QStringLiteral("state")) {
        if (selected.isEmpty()) {
            return {QVariantMap{{"players", players}}, {}};
        }
        const auto info = properties(selected, player);
        const auto track = qdbus_cast<QVariantMap>(info.value(QStringLiteral("Metadata")));
        const auto art = QUrl(track.value(QStringLiteral("mpris:artUrl")).toString());
        return {QVariantMap{{"players", players}, {"player", selected}, {"isPlaying", info.value("PlaybackStatus") == QStringLiteral("Playing")},
            {"title", track.value("xesam:title")}, {"artist", track.value("xesam:artist").toStringList().join(QStringLiteral(", "))},
            {"album", track.value("xesam:album")}, {"art", art.isLocalFile() ? art.toString() : QString{}},
            {"length", track.value("mpris:length").toLongLong() / 1000}, {"position", info.value("Position").toLongLong() / 1000},
            {"volume", qRound(info.value("Volume").toDouble() * 100.0)}, {"canVolume", info.contains("Volume") && info.value("CanControl").toBool()},
            {"canSeek", info.value("CanSeek")}, {"canPlay", info.value("CanPlay")}, {"canPause", info.value("CanPause")},
            {"canNext", info.value("CanGoNext")}, {"canPrevious", info.value("CanGoPrevious")}}, {}};
    }
    if (!ids.contains(requested)) {
        return {{}, QStringLiteral("Select an available desktop player.")};
    }
    const auto action = args.value(0);
    if (action == QStringLiteral("Play") || action == QStringLiteral("Pause") || action == QStringLiteral("Previous") || action == QStringLiteral("Next")) {
        return call(requested, player, action);
    }
    bool valid = false;
    const auto amount = args.value(2).toLongLong(&valid);
    if (valid && amount >= 0 && action == QStringLiteral("volume") && amount <= 100) {
        return call(requested, props, QStringLiteral("Set"), {player, QStringLiteral("Volume"), QVariant::fromValue(QDBusVariant(amount / 100.0))});
    }
    if (valid && amount >= 0 && action == QStringLiteral("position")) {
        const auto metadata = qdbus_cast<QVariantMap>(properties(requested, player).value("Metadata"));
        const auto trackId = qvariant_cast<QDBusObjectPath>(metadata.value("mpris:trackid"));
        if (!trackId.path().isEmpty() && amount <= metadata.value("mpris:length").toLongLong() / 1000) {
            return call(requested, player, QStringLiteral("SetPosition"), {QVariant::fromValue(trackId), amount * 1000});
        }
    }
    return {{}, QStringLiteral("This media control is unavailable.")};
}
}
