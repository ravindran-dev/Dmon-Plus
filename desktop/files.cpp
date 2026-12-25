// SPDX-License-Identifier: MIT
#include "desktop/files.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QLocale>
#include <QMimeDatabase>
#include <QPointer>
#include <QProcess>
#include <QStandardPaths>

namespace {
QString kindOf(const QMimeType &type)
{
    const auto name = type.name();
    if (name.startsWith(QLatin1String("image/"))) {
        return QStringLiteral("image");
    }
    if (name.startsWith(QLatin1String("video/"))) {
        return QStringLiteral("video");
    }
    if (name.startsWith(QLatin1String("audio/"))) {
        return QStringLiteral("media");
    }
    if (name == QLatin1String("application/pdf")) {
        return QStringLiteral("pdf");
    }
    return type.inherits(QStringLiteral("text/plain")) ? QStringLiteral("text") : QStringLiteral("file");
}

QMimeType typeOf(const QString &name) { return QMimeDatabase().mimeTypeForFile(name, QMimeDatabase::MatchExtension); }

QImage render(const QString &program, const QStringList &args)
{
    const auto tool = QStandardPaths::findExecutable(program);
    if (tool.isEmpty()) {
        return {};
    }
    QProcess process;
    process.setStandardErrorFile(QProcess::nullDevice());
    process.start(tool, args);
    if (!process.waitForFinished(6000)) {
        process.kill();
        process.waitForFinished(1000);
        return {};
    }
    return QImage::fromData(process.readAllStandardOutput());
}

QImage previewOf(const QString &path, int edge)
{
    if (!QFileInfo(path).isFile()) {
        return {};
    }
    const auto kind = kindOf(typeOf(path));
    if (kind == QLatin1String("pdf")) {
        return render(QStringLiteral("pdftoppm"), {QStringLiteral("-png"), QStringLiteral("-singlefile"),
            QStringLiteral("-scale-to"), QString::number(edge), path});
    }
    if (kind == QLatin1String("video")) {
        return render(QStringLiteral("ffmpegthumbnailer"), {QStringLiteral("-i"), path, QStringLiteral("-o"), QStringLiteral("-"),
            QStringLiteral("-c"), QStringLiteral("png"), QStringLiteral("-s"), QString::number(edge)});
    }
    QImageReader reader(path);
    reader.setAutoTransform(true);
    const auto size = reader.size();
    if (size.isValid() && qMax(size.width(), size.height()) > edge) {
        reader.setScaledSize(size.scaled(edge, edge, Qt::KeepAspectRatio).expandedTo({1, 1}));
    }
    return reader.read();
}

class PreviewResponse final : public QQuickImageResponse {
public:
    QImage image;
    QQuickTextureFactory *textureFactory() const override { return QQuickTextureFactory::textureFactoryForImage(image); }
};
}

QVariantList LocalFiles::places() const
{
    const QList<std::tuple<QStandardPaths::StandardLocation, QString, QString>> known{
        {QStandardPaths::HomeLocation, tr("Home"), QStringLiteral("home")},
        {QStandardPaths::DownloadLocation, tr("Downloads"), QStringLiteral("receive")},
        {QStandardPaths::DesktopLocation, tr("Desktop"), QStringLiteral("desktop")},
        {QStandardPaths::DocumentsLocation, tr("Documents"), QStringLiteral("text")},
        {QStandardPaths::PicturesLocation, tr("Pictures"), QStringLiteral("image")},
        {QStandardPaths::MusicLocation, tr("Music"), QStringLiteral("media")},
        {QStandardPaths::MoviesLocation, tr("Videos"), QStringLiteral("video")}};
    QVariantList list;
    QStringList seen;
    for (const auto &[location, label, glyph] : known) {
        const auto path = QStandardPaths::writableLocation(location);
        if (!path.isEmpty() && QFileInfo(path).isDir() && !seen.contains(path)) {
            seen.push_back(path);
            list.push_back(QVariantMap{{QStringLiteral("label"), label}, {QStringLiteral("glyph"), glyph},
                {QStringLiteral("url"), QUrl::fromLocalFile(path)}});
        }
    }
    return list;
}

QString LocalFiles::kind(const QString &name) const { return kindOf(typeOf(name)); }

QString LocalFiles::preview(const QUrl &file) const
{
    const auto type = kind(file.fileName());
    if (type != QLatin1String("image") && type != QLatin1String("video") && type != QLatin1String("pdf")) {
        return {};
    }
    // Encoded, so that no character in a file name can be read as part of the address.
    return QStringLiteral("image://preview/")
        + QString::fromLatin1(file.toLocalFile().toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
}

QVariantMap LocalFiles::describe(const QUrl &file) const
{
    const QFileInfo info(file.toLocalFile());
    if (!info.isFile()) {
        return {};
    }
    const auto type = QMimeDatabase().mimeTypeForFile(info);
    const QLocale locale;
    QVariantMap result{{QStringLiteral("name"), info.fileName()}, {QStringLiteral("type"), type.comment()},
        {QStringLiteral("size"), locale.formattedDataSize(info.size(), 1)},
        {QStringLiteral("modified"), locale.toString(info.lastModified(), QLocale::ShortFormat)}};
    if (kindOf(type) == QLatin1String("text")) {
        QFile text(info.filePath());
        if (text.open(QIODevice::ReadOnly)) {
            result.insert(QStringLiteral("text"), QString::fromUtf8(text.read(3000)));
        }
    }
    return result;
}

PreviewProvider::PreviewProvider() { pool.setMaxThreadCount(3); }

PreviewProvider::~PreviewProvider()
{
    pool.clear();
    pool.waitForDone();
}

QQuickImageResponse *PreviewProvider::requestImageResponse(const QString &id, const QSize &size)
{
    auto *response = new PreviewResponse;
    const QPointer<PreviewResponse> target(response);
    const auto path = QString::fromUtf8(QByteArray::fromBase64(id.toLatin1(), QByteArray::Base64UrlEncoding));
    const int edge = qBound(32, qMax(size.width(), size.height()), 1024);
    pool.start([target, path, edge] {
        const auto image = previewOf(path, edge);
        QMetaObject::invokeMethod(qApp, [target, image] {
            if (target) {
                target->image = image;
                emit target->finished();
            }
        }, Qt::QueuedConnection);
    });
    return response;
}
