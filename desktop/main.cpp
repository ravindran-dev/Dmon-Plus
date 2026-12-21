// SPDX-License-Identifier: MIT
#include "cli/cli.h"
#include "desktop/controller.h"

#include <QApplication>
#include <QFileInfo>
#include <QIcon>
#include <QMenu>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSystemTrayIcon>
#include <QWindow>

int main(int argc, char **argv)
{
    if (argc > 1 && QByteArray(argv[1]) == "--cli") {
        QCoreApplication app(argc, argv);
        auto args = app.arguments().mid(2);
        if (args.isEmpty()) {
            args.append(QStringLiteral("--help"));
        }
        return runCli(args);
    }
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("Dmon"));
    app.setOrganizationDomain(QStringLiteral("dmon.local"));
    app.setApplicationName(QStringLiteral("Dmon Plus"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("org.dmon.Plus"));
    const QIcon icon(QStringLiteral(":/branding/dmon-plus.svg"));
    app.setWindowIcon(icon);
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    Controller controller;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("plus"), &controller);
    engine.rootContext()->setContextProperty(QStringLiteral("initialFiles"), app.arguments().mid(1));
    engine.load(QUrl(QStringLiteral("qrc:/desktop/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    auto *window = qobject_cast<QWindow *>(engine.rootObjects().constFirst());
    QSystemTrayIcon tray(icon);
    QMenu menu;
    if (window && QSystemTrayIcon::isSystemTrayAvailable()) {
        auto *open = menu.addAction(QStringLiteral("Open Dmon Plus"));
        QObject::connect(open, &QAction::triggered, window, [window] { window->show(); window->requestActivate(); });
        auto *discover = menu.addAction(QStringLiteral("Discover devices"));
        QObject::connect(discover, &QAction::triggered, &controller, [&controller] { controller.action(QStringLiteral("discover")); });
        menu.addSeparator();
        menu.addAction(QStringLiteral("Quit"), &app, &QApplication::quit);
        tray.setContextMenu(&menu);
        tray.setToolTip(QStringLiteral("Dmon Plus"));
        QObject::connect(&tray, &QSystemTrayIcon::activated, open, [open](QSystemTrayIcon::ActivationReason reason) {
            if (reason == QSystemTrayIcon::Trigger) {
                open->trigger();
            }
        });
        tray.show();
    }
    return app.exec();
}
