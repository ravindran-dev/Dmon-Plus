// SPDX-License-Identifier: MIT
#pragma once

#include <QObject>
#include <QQuickAsyncImageProvider>
#include <QThreadPool>
#include <QUrl>
#include <QVariant>

// What the file picker shows about files on this computer.
class LocalFiles final : public QObject {
    Q_OBJECT

public:
    using QObject::QObject;
    Q_INVOKABLE QVariantList places() const;
    // The icon for a file, from its name alone.
    Q_INVOKABLE QString kind(const QString &name) const;
    // An image source for files that have a picture, or nothing.
    Q_INVOKABLE QString preview(const QUrl &file) const;
    Q_INVOKABLE QVariantMap describe(const QUrl &file) const;
};

class PreviewProvider final : public QQuickAsyncImageProvider {
public:
    PreviewProvider();
    ~PreviewProvider() override;
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &size) override;

private:
    QThreadPool pool;
};
