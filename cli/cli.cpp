// SPDX-License-Identifier: MIT
#include "cli/cli.h"
#include "core/backend.h"
#include <QJsonDocument>
#include <QTextStream>

int runCli(QStringList args)
{
    const bool json = args.removeAll(QStringLiteral("--json"));
    QTextStream out(stdout);
    QTextStream err(stderr);
    const QString command = args.takeFirst();
    if (command == QStringLiteral("--help") || command == QStringLiteral("help")) {
        out << "Dmon Plus\n"
               "dmon-plus-cli [--json] devices | doctor | discover | transfers\n"
               "dmon-plus-cli [--json] status | pair | reject | unpair | ping | battery | ring | fingerprint DEVICE\n"
               "dmon-plus-cli [--json] accept DEVICE VERIFICATION_CODE\n"
               "dmon-plus-cli [--json] send DEVICE FILE [FILE ...]\n"
               "dmon-plus-cli [--json] permissions DEVICE [CAPABILITY on|off]\n"
               "dmon-plus-cli [--json] address IP\n";
        return 0;
    }
    const QHash<QString, QPair<int, int>> counts = {
        {"devices", {0, 0}}, {"doctor", {0, 0}}, {"discover", {0, 0}}, {"transfers", {0, 0}},
        {"status", {1, 1}}, {"pair", {1, 1}}, {"accept", {2, 2}}, {"reject", {1, 1}}, {"unpair", {1, 1}},
        {"ping", {1, 1}}, {"battery", {1, 1}}, {"ring", {1, 1}}, {"fingerprint", {1, 1}}, {"send", {2, 1001}},
        {"permissions", {1, 3}}, {"address", {1, 1}}
    };
    auto finish = [&](Plus::Reply result, int code) {
        if (json) {
            const QVariantMap payload = result
                ? QVariantMap{{"ok", true}, {"result", result.data}}
                : QVariantMap{{"ok", false}, {"error", QVariantMap{{"code", code}, {"message", result.error}}}};
            out << QJsonDocument::fromVariant(payload).toJson(QJsonDocument::Compact);
        } else if (!result) {
            err << result.error << '\n';
        } else if (command == QStringLiteral("devices")) {
            const auto devices = result.data.toMap().value(QStringLiteral("devices")).toList();
            for (const auto &entry : devices) {
                const auto device = entry.toMap();
                out << device.value("id").toString() << '\t' << device.value("name").toString() << '\t'
                    << (device.value("isPaired").toBool() ? "paired" : "unpaired") << '\t'
                    << (device.value("isReachable").toBool() ? "online" : "offline") << '\n';
            }
            if (devices.isEmpty()) {
                out << "No devices discovered.\n";
            }
        } else if (result.data.typeId() == QMetaType::QString) {
            out << result.data.toString() << '\n';
        } else if (result.data.isValid()) {
            out << QJsonDocument::fromVariant(result.data).toJson(QJsonDocument::Indented);
        } else {
            out << "Request sent.\n";
        }
        return code;
    };
    if (!counts.contains(command) || args.size() < counts.value(command).first || args.size() > counts.value(command).second
        || (command == QStringLiteral("permissions") && args.size() == 2)) {
        return finish({{}, QStringLiteral("Invalid arguments. Run dmon-plus-cli --help.")}, 2);
    }
    QString device;
    if (!args.isEmpty() && command != QStringLiteral("address")) {
        device = args.takeFirst();
    }
    const auto result = Plus::Backend{}.perform(command, device, args);
    if (!result) {
        return finish(result, command == QStringLiteral("doctor") ? 3 : 1);
    }
    if (command == QStringLiteral("doctor") && !result.data.toMap().value(QStringLiteral("managed")).toBool()) {
        return finish({{}, QStringLiteral("Stock KDE Connect is active. Start the packaged Dmon Plus backend to enable pairing and sharing.")}, 3);
    }
    return finish(result, 0);
}
