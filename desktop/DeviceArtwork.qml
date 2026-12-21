// SPDX-License-Identifier: MIT
import QtQuick

Item {
    id: art
    required property var design
    property bool desktopDevice: false
    property bool connected: false
    implicitWidth: desktopDevice ? 92 : 76
    implicitHeight: desktopDevice ? 138 : 132

    Rectangle {
        id: shell
        width: parent.width - 3
        height: art.desktopDevice ? 62 : parent.height - 4
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: art.desktopDevice ? -8 : 0
        radius: art.desktopDevice ? 7 : 14
        antialiasing: true
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(art.design.line, 1.35) }
            GradientStop { position: 0.45; color: art.design.raised }
            GradientStop { position: 1; color: Qt.lighter(art.design.line, 1.12) }
        }
        border.color: Qt.lighter(art.design.line, 1.45)
        border.width: 1

        Rectangle {
            id: screen
            anchors.fill: parent
            anchors.margins: 4
            radius: art.desktopDevice ? 4 : 10
            color: art.design.background
            antialiasing: true
            clip: true

            Rectangle {
                width: screen.width * 2
                height: art.desktopDevice ? 16 : 42
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 15
                rotation: art.desktopDevice ? -18 : -40
                opacity: art.connected ? 0.70 : 0.38
                gradient: Gradient {
                    GradientStop { position: 0; color: art.design.accent }
                    GradientStop { position: 1; color: art.design.raised }
                }
            }
            Rectangle {
                visible: !art.desktopDevice
                anchors.top: parent.top
                anchors.topMargin: 4
                anchors.horizontalCenter: parent.horizontalCenter
                width: 21; height: 5; radius: 3
                color: art.design.background
            }
            Rectangle {
                visible: !art.desktopDevice
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                anchors.horizontalCenter: parent.horizontalCenter
                width: 23; height: 2; radius: 1
                color: Qt.alpha(art.design.foreground, 0.55)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 26; height: 26; radius: 13
                color: art.connected ? art.design.accent : Qt.alpha(art.design.raised, 0.85)
                DmonIcon {
                    anchors.centerIn: parent
                    width: 15; height: 15
                    glyph: art.connected ? "check" : art.desktopDevice ? "desktop" : "phone"
                    ink: art.connected ? art.design.onAccent : art.design.muted
                }
            }
        }
    }
    Rectangle {
        visible: art.desktopDevice
        anchors.top: shell.bottom
        anchors.horizontalCenter: shell.horizontalCenter
        width: 11; height: 10; radius: 2
        color: art.design.line
        Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: 29; height: 3; radius: 1.5; color: Qt.lighter(art.design.line, 1.25) }
    }
}
