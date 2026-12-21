// SPDX-License-Identifier: MIT
#pragma once

#include <QVariant>

namespace Plus {
struct Reply {
    QVariant data;
    QString error;
    explicit operator bool() const { return error.isEmpty(); }
};

class Adapter {
public:
    virtual ~Adapter() = default;
    virtual Reply devices() const = 0;
    virtual Reply perform(const QString &action, const QString &device, const QStringList &args) const = 0;
};
}
