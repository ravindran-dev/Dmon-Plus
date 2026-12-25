// SPDX-License-Identifier: MIT
#include "core/backend.h"
#include "core/media.h"

#include <QDBusMetaType>
#include <QDBusMessage>
#include <QDBusVariant>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHostAddress>
#include <QJsonDocument>
#include <QJsonArray>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>

namespace Plus {
namespace {
struct Capability {
    const char *key;
    const char *title;
    const char *plugin;
};

constexpr Capability Features[] = {
    {"files", "File sharing", "share"}, {"clipboard", "Clipboard", "clipboard"},
    {"notifications", "Phone notifications", "notifications"}, {"media-control", "Control desktop media", "mpriscontrol"},
    {"desktop-volume", "Control desktop volume", "systemvolume"},
    {"phone-media", "Control phone media", "mprisremote"}, {"browse", "Browse phone files", "sftp"},
    {"messages", "Messages", "sms"}, {"ring", "Find phone", "findmyphone"}, {"find-desktop", "Find desktop", "findthisdevice"},
    {"theme", "Share theme colours", "dmontheme"}
};

Reply fail(const QString &error) { return {{}, error}; }

Reply call(const QString &path, const QString &iface, const QString &method, const QVariantList &args = {})
{
    auto message = QDBusMessage::createMethodCall(Service, path, iface, method);
    message.setArguments(args);
    const auto result = QDBusConnection::sessionBus().call(message, QDBus::Block, method == QStringLiteral("mountAndWait") ? 15000 : 2500);
    if (result.type() == QDBusMessage::ErrorMessage) {
        return fail(result.errorMessage());
    }
    return {result.arguments().value(0), {}};
}

QVariantMap properties(const QString &path, const QString &iface)
{
    const auto result = call(path, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"), {iface});
    return result ? qdbus_cast<QVariantMap>(result.data) : QVariantMap{};
}

QString pathOf(const QString &id) { return Root + QStringLiteral("/devices/") + id; }

bool validId(const QString &id)
{
    static const QRegularExpression pattern(QStringLiteral("^[a-zA-Z0-9_]{1,128}$"));
    return pattern.match(id).hasMatch();
}

bool managed()
{
    return call(Root, Daemon, QStringLiteral("dmonPlusBackendVersion")).data.toInt() == 1;
}

QStringList strings(const Reply &result) { return result ? qdbus_cast<QStringList>(result.data) : QStringList{}; }

Reply rows(Reply result)
{
    if (result) {
        QVariantList entries;
        for (const auto &item : qdbus_cast<QVariantList>(result.data)) {
            entries.push_back(qdbus_cast<QVariantMap>(item));
        }
        result.data = entries;
    }
    return result;
}

QVariantMap describe(const QString &id)
{
    const auto path = pathOf(id);
    auto device = properties(path, Device);
    if (device.isEmpty()) {
        return {};
    }
    device.insert(QStringLiteral("id"), id);
    const bool online = device.value(QStringLiteral("isReachable")).toBool();
    const bool paired = device.value(QStringLiteral("isPaired")).toBool();
    if (paired && online) {
        const auto loaded = strings(call(path, Device, QStringLiteral("loadedPlugins")));
        device.insert(QStringLiteral("loaded"), loaded);
        if (loaded.contains(QStringLiteral("kdeconnect_battery"))) {
            const auto battery = properties(path + QStringLiteral("/battery"), Device + QStringLiteral(".battery"));
            const auto level = battery.value(QStringLiteral("charge"), -1).toInt();
            if (level >= 0 && level <= 100 && battery.value(QStringLiteral("hasBattery")).toBool()) {
                device.insert(QStringLiteral("battery"), level);
                device.insert(QStringLiteral("charging"), battery.value(QStringLiteral("isCharging")));
            }
        }
        if (loaded.contains(QStringLiteral("kdeconnect_connectivity_report"))) {
            const auto network = properties(path + QStringLiteral("/connectivity_report"), Device + QStringLiteral(".connectivity_report"));
            device.insert(QStringLiteral("network"), network);
        }
    }
    return device;
}

Reply pluginCall(const QString &path, const QString &plugin, const QString &method, const QVariantList &args = {})
{
    return call(path + QLatin1Char('/') + plugin, Device + QLatin1Char('.') + plugin, method, args);
}

Reply files(const QString &path, const QStringList &inputs)
{
    QStringList urls;
    for (const auto &input : inputs) {
        const auto url = QUrl(input);
        const QString file = url.isLocalFile() ? url.toLocalFile() : input;
        const QFileInfo info(file);
        if (!info.isFile() || !info.isReadable()) {
            return fail(QStringLiteral("Choose a readable regular file: %1").arg(input));
        }
        urls.push_back(QUrl::fromLocalFile(info.absoluteFilePath()).toString());
    }
    if (urls.isEmpty()) {
        return fail(QStringLiteral("Choose at least one file."));
    }
    auto result = pluginCall(path, QStringLiteral("share"), QStringLiteral("shareUrls"), {urls});
    if (result) {
        result.data = QVariantMap{{QStringLiteral("submitted"), urls.size()}};
    }
    return result;
}
}

QString transferHistory()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + QStringLiteral("/dmon-plus/transfers.json");
}

QVariantList capabilities()
{
    QVariantList list;
    for (const auto &capability : Features) {
        list.push_back(QVariantMap{{QStringLiteral("key"), QString::fromLatin1(capability.key)},
            {QStringLiteral("label"), QString::fromLatin1(capability.title)}});
    }
    return list;
}

Reply Backend::devices() const
{
    const auto response = call(Root, Daemon, QStringLiteral("devices"), {false, false});
    if (!response) {
        return response;
    }
    QVariantList list;
    for (const auto &id : strings(response)) {
        if (validId(id)) {
            const auto device = describe(id);
            if (!device.isEmpty()) {
                list.push_back(device);
            }
        }
    }
    const auto name = call(Root, Daemon, QStringLiteral("announcedName"));
    return {QVariantMap{{QStringLiteral("devices"), list}, {QStringLiteral("name"), name.data}, {QStringLiteral("managed"), managed()}}, {}};
}

Reply Backend::perform(const QString &action, const QString &id, const QStringList &args) const
{
    if (action == QStringLiteral("desktop-media")) {
        return desktopMedia(args);
    }
    if (action == QStringLiteral("devices") || action == QStringLiteral("doctor")) {
        return devices();
    }
    if (action == QStringLiteral("transfers")) {
        QFile file(transferHistory());
        if (!file.exists()) {
            return {QVariantList{}, {}};
        }
        if (!file.open(QIODevice::ReadOnly)) {
            return fail(file.errorString());
        }
        QJsonParseError error;
        const auto doc = QJsonDocument::fromJson(file.read(1024 * 1024), &error);
        return doc.isArray() ? Reply{doc.array().toVariantList(), {}} : fail(error.errorString());
    }
    if (action == QStringLiteral("received-file")) {
        const auto records = perform(QStringLiteral("transfers"), {}, {}).data.toList();
        for (const auto &record : records) {
            const auto entry = record.toMap();
            if (entry.value(QStringLiteral("id")).toString() != args.value(0) || args.value(0).isEmpty()
                || entry.value(QStringLiteral("direction")) != QStringLiteral("received")) {
                continue;
            }
            auto file = entry.value(QStringLiteral("path")).toString();
            if (file.isEmpty()) {
                // Records from before the path was kept. The file is where the device saves now, or was in Downloads.
                const auto folder = perform(QStringLiteral("destination"), id, {}).data.toString();
                const auto downloads = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
                file = (folder.isEmpty() ? downloads : folder) + QLatin1Char('/') + QFileInfo(entry.value(QStringLiteral("name")).toString()).fileName();
            }
            return QFileInfo(file).isFile() ? Reply{file, {}} : fail(QStringLiteral("This file is no longer where it was saved. It may have been moved or deleted."));
        }
        return fail(QStringLiteral("This transfer is no longer in the history."));
    }
    if (action == QStringLiteral("discover")) {
        return call(Root, Daemon, QStringLiteral("forceOnNetworkChange"));
    }
    if (action == QStringLiteral("address")) {
        QHostAddress address;
        if (!address.setAddress(args.value(0)) || address.isNull() || address.isMulticast() || address == QHostAddress::Broadcast) {
            return fail(QStringLiteral("Enter a unicast IPv4 or IPv6 address."));
        }
        auto configured = properties(Root, Daemon).value(QStringLiteral("customDevices")).toStringList();
        if (!configured.contains(address.toString())) {
            configured.push_back(address.toString());
        }
        return call(Root, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"),
                    {Daemon, QStringLiteral("customDevices"), QVariant::fromValue(QDBusVariant(configured))});
    }
    if (!validId(id)) {
        return fail(QStringLiteral("Choose a device ID shown by dmon-plus-cli devices."));
    }
    const auto path = pathOf(id);
    const auto device = describe(id);
    if (device.isEmpty()) {
        return fail(QStringLiteral("Unknown device."));
    }
    const bool paired = device.value(QStringLiteral("isPaired")).toBool();
    const bool online = device.value(QStringLiteral("isReachable")).toBool();
    if (action == QStringLiteral("status")) {
        return {device, {}};
    }
    if (action == QStringLiteral("battery")) {
        if (!device.contains(QStringLiteral("battery"))) {
            return fail(QStringLiteral("Battery information is unavailable."));
        }
        return {QVariantMap{{QStringLiteral("battery"), device.value(QStringLiteral("battery"))},
            {QStringLiteral("charging"), device.value(QStringLiteral("charging"))}}, {}};
    }
    if (action == QStringLiteral("fingerprint")) {
        return call(path, Device, QStringLiteral("encryptionInfo"));
    }
    if (action == QStringLiteral("unpair")) {
        return paired ? call(path, Device, QStringLiteral("unpair")) : fail(QStringLiteral("Device is not paired."));
    }
    if (action == QStringLiteral("pair") || action == QStringLiteral("accept") || action == QStringLiteral("reject")) {
        if (!managed() || paired || !online) {
            return fail(QStringLiteral("Pairing requires the Dmon Plus backend and an online, unpaired device."));
        }
        const bool incoming = device.value(QStringLiteral("isPairRequestedByPeer")).toBool();
        if (action == QStringLiteral("accept")) {
            const auto code = device.value(QStringLiteral("verificationKey")).toString();
            if (!incoming || code.isEmpty() || args.value(0).compare(code, Qt::CaseInsensitive) != 0) {
                return fail(QStringLiteral("Compare the verification code on both devices before accepting."));
            }
            return call(path, Device, QStringLiteral("acceptPairing"));
        }
        if (action == QStringLiteral("reject")) {
            return call(path, Device, QStringLiteral("cancelPairing"));
        }
        if (incoming || device.value(QStringLiteral("isPairRequested")).toBool()) {
            return fail(QStringLiteral("A pairing request is already pending."));
        }
        return call(path, Device, QStringLiteral("requestPairing"));
    }
    if (!paired) {
        return fail(QStringLiteral("Pair the device first."));
    }
    if (action == QStringLiteral("permissions")) {
        if (!managed()) {
            return fail(QStringLiteral("Capability controls require the Dmon Plus backend."));
        }
        const auto supported = device.value(QStringLiteral("supportedPlugins")).toStringList();
        QVariantList results;
        for (const auto &entry : Features) {
            const auto key = QString::fromLatin1(entry.key);
            const auto plugin = QStringLiteral("kdeconnect_") + QString::fromLatin1(entry.plugin);
            const bool available = supported.contains(plugin);
            if (!args.isEmpty() && args.value(0) == key) {
                if (!available || (args.value(1) != QStringLiteral("on") && args.value(1) != QStringLiteral("off"))) {
                    return fail(QStringLiteral("Unsupported capability or permission value."));
                }
                return call(path, Device, QStringLiteral("setPluginEnabled"), {plugin, args[1] == QStringLiteral("on")});
            }
            const auto allowed = available ? call(path, Device, QStringLiteral("isPluginEnabled"), {plugin}) : Reply{};
            results.push_back(QVariantMap{{QStringLiteral("key"), key}, {QStringLiteral("label"), QString::fromLatin1(entry.title)},
                {QStringLiteral("available"), available}, {QStringLiteral("enabled"), allowed.data.toBool()}});
        }
        return args.isEmpty() ? Reply{results, {}} : fail(QStringLiteral("Unknown capability."));
    }
    if (!online) {
        return fail(QStringLiteral("Device is offline."));
    }
    if (action == QStringLiteral("ping")) {
        return pluginCall(path, QStringLiteral("ping"), QStringLiteral("sendPing"));
    }
    if (!managed()) {
        return fail(QStringLiteral("This operation needs the Dmon Plus backend."));
    }
    const auto loaded = device.value(QStringLiteral("loaded")).toStringList();
    auto require = [&](const QString &plugin, const QString &method, const QVariantList &arguments = {}) {
        return loaded.contains(QStringLiteral("kdeconnect_") + plugin)
            ? pluginCall(path, plugin, method, arguments)
            : fail(QStringLiteral("Enable this capability for the device first."));
    };
    if (action == QStringLiteral("active-transfers")) {
        return rows(require(QStringLiteral("share"), QStringLiteral("activeTransfers")));
    }
    if (action == QStringLiteral("cancel-transfer")) {
        const auto result = require(QStringLiteral("share"), QStringLiteral("cancelTransfer"), {args.value(0)});
        return result && !result.data.toBool() ? fail(QStringLiteral("This transfer has already finished or cannot be cancelled.")) : result;
    }
    if (action == QStringLiteral("sms") || action == QStringLiteral("sms-thread") || action == QStringLiteral("sms-fetch") || action == QStringLiteral("sms-send")) {
        if (!loaded.contains(QStringLiteral("kdeconnect_sms"))) {
            return fail(QStringLiteral("Enable messages for this device first."));
        }
        const auto conversations = Device + QStringLiteral(".conversations");
        bool valid = false;
        const auto thread = args.value(0).toLongLong(&valid);
        if (action == QStringLiteral("sms")) {
            return rows(call(path, conversations, QStringLiteral("dmonThreads")));
        }
        if (action == QStringLiteral("sms-fetch") && args.isEmpty()) {
            return call(path, conversations, QStringLiteral("requestAllConversationThreads"));
        }
        if (action == QStringLiteral("sms-send")) {
            const auto sent = call(path, conversations, QStringLiteral("dmonSend"), {valid ? thread : -1, args.value(1), args.value(2)});
            return sent && !sent.data.toBool() ? fail(QStringLiteral("Enter a valid phone number and message, or select a conversation.")) : sent;
        }
        if (!valid || thread < 0) {
            return fail(QStringLiteral("Choose a conversation."));
        }
        if (action == QStringLiteral("sms-fetch")) {
            return call(path + QStringLiteral("/sms"), Device + QStringLiteral(".sms"), QStringLiteral("requestConversation"), {thread, -1ll, 40ll});
        }
        return rows(call(path, conversations, QStringLiteral("dmonMessages"), {thread}));
    }
    if (action == QStringLiteral("open-destination")) {
        return require(QStringLiteral("share"), QStringLiteral("receiveDirectory"));
    }
    if (action == QStringLiteral("ring")) {
        return require(QStringLiteral("findmyphone"), QStringLiteral("ring"));
    }
    if (action == QStringLiteral("send")) {
        return loaded.contains(QStringLiteral("kdeconnect_share")) ? files(path, args) : fail(QStringLiteral("Enable file sharing first."));
    }
    if (action == QStringLiteral("link")) {
        const QUrl url(args.value(0), QUrl::StrictMode);
        if (!url.isValid() || url.host().isEmpty() || !url.userInfo().isEmpty() || (url.scheme() != QStringLiteral("http") && url.scheme() != QStringLiteral("https"))) {
            return fail(QStringLiteral("Enter a complete HTTP or HTTPS link."));
        }
        return require(QStringLiteral("share"), QStringLiteral("shareUrl"), {url.toString()});
    }
    if (action == QStringLiteral("destination") && args.isEmpty()) {
        return require(QStringLiteral("share"), QStringLiteral("receiveDirectory"));
    }
    if (action == QStringLiteral("destination")) {
        auto answer = require(QStringLiteral("share"), QStringLiteral("setDestination"), {args.value(0)});
        return answer && !answer.data.toBool() ? fail(QStringLiteral("Choose an existing writable directory.")) : answer;
    }
    if (action == QStringLiteral("clipboard")) {
        if (args.value(0).isEmpty()) {
            return fail(QStringLiteral("There is no shareable clipboard text."));
        }
        const auto result = require(QStringLiteral("clipboard"), QStringLiteral("sendClipboardText"), {args[0]});
        return result && !result.data.toBool() ? fail(QStringLiteral("The device could not receive clipboard text.")) : result;
    }
    if (action == QStringLiteral("notifications") || action == QStringLiteral("dismiss") || action == QStringLiteral("reply")) {
        const auto plugin = QStringLiteral("notifications");
        const auto current = require(plugin, QStringLiteral("activeNotifications"));
        if (!current) {
            return current;
        }
        const auto ids = strings(current);
        QVariantList items;
        for (const auto &key : ids) {
            if (!validId(key)) {
                continue;
            }
            const auto itemPath = path + QStringLiteral("/notifications/") + key;
            const auto iface = Device + QStringLiteral(".notifications.notification");
            if (action == QStringLiteral("dismiss") && key == args.value(0)) {
                return call(itemPath, iface, QStringLiteral("dismiss"));
            }
            if (action == QStringLiteral("reply") && key == args.value(0) && !args.value(1).trimmed().isEmpty()) {
                return call(itemPath, iface, QStringLiteral("sendReply"), {args[1]});
            }
            auto item = properties(itemPath, iface);
            item.insert(QStringLiteral("id"), key);
            items.push_back(item);
        }
        return action == QStringLiteral("notifications") ? Reply{items, {}} : fail(QStringLiteral("Notification is no longer available."));
    }
    if (action == QStringLiteral("media")) {
        const auto plugin = QStringLiteral("mprisremote");
        if (!loaded.contains(QStringLiteral("kdeconnect_mprisremote"))) {
            return fail(QStringLiteral("Enable phone media control first."));
        }
        const auto playerPath = path + QLatin1Char('/') + plugin;
        const auto iface = Device + QLatin1Char('.') + plugin;
        auto state = properties(playerPath, iface);
        const auto art = QUrl(state.value(QStringLiteral("localAlbumArtUrl")).toString());
        if (art.isLocalFile()) state.insert(QStringLiteral("art"), art.toString());
        state.insert(QStringLiteral("canVolume"), state.contains(QStringLiteral("volume")));
        if (args.isEmpty()) {
            return {state, {}};
        }
        const QString verb = args.value(0);
        static const QStringList controls{QStringLiteral("Play"), QStringLiteral("Pause"), QStringLiteral("Previous"), QStringLiteral("Next")};
        if (controls.contains(verb) && !state.value(QStringLiteral("player")).toString().isEmpty()) {
            return require(plugin, QStringLiteral("sendAction"), {verb});
        }
        if (verb == QStringLiteral("refresh")) {
            return require(plugin, QStringLiteral("requestPlayerList"));
        }
        QVariant value;
        if (verb == QStringLiteral("player") && state.value(QStringLiteral("playerList")).toStringList().contains(args.value(1))) {
            value = args[1];
        } else if (verb == QStringLiteral("volume") || verb == QStringLiteral("position")) {
            bool valid = false;
            const auto amount = args.value(1).toInt(&valid);
            if (valid && amount >= 0 && ((verb == QStringLiteral("volume") && amount <= 100)
                || (verb == QStringLiteral("position") && state.value(QStringLiteral("canSeek")).toBool() && amount <= state.value(QStringLiteral("length")).toInt()))) {
                value = amount;
            }
        }
        if (!value.isValid() || state.value(QStringLiteral("playerList")).toStringList().isEmpty()) {
            return fail(QStringLiteral("The player or requested media control is unavailable."));
        }
        return call(playerPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"),
                    {iface, verb, QVariant::fromValue(QDBusVariant(value))});
    }
    if (action == QStringLiteral("browse")) {
        const auto plugin = QStringLiteral("sftp");
        const auto mounted = require(plugin, QStringLiteral("mountAndWait"));
        if (!mounted) {
            return mounted;
        }
        if (!mounted.data.toBool()) {
            return fail(QStringLiteral("The phone could not mount its shared folders. Check Android folder access and sshfs."));
        }
        const auto mount = require(plugin, QStringLiteral("mountPoint"));
        if (mount && !QFileInfo(mount.data.toString()).isDir()) {
            return fail(QStringLiteral("The shared folder mount is no longer available."));
        }
        return mount;
    }
    return fail(QStringLiteral("Unknown action."));
}
}
