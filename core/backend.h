// SPDX-License-Identifier: MIT
#pragma once

#include "protocol/adapter.h"
#include <QDBusConnection>

namespace Plus {
inline const QString Service = QStringLiteral("org.kde.kdeconnect");
inline const QString Root = QStringLiteral("/modules/kdeconnect");
inline const QString Daemon = Service + QStringLiteral(".daemon");
inline const QString Device = Service + QStringLiteral(".device");

class Backend final : public Adapter {
public:
    Reply devices() const override;
    Reply perform(const QString &action, const QString &device, const QStringList &args) const override;
};

QString transferHistory();
QVariantList capabilities();
}
