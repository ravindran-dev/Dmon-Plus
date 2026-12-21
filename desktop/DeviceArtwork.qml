// SPDX-License-Identifier: MIT
import QtQuick

Item {
    id: art
    required property var design
    property bool desktopDevice: false
    property bool connected: false
    implicitWidth: 170
    implicitHeight: 141

    Canvas {
        id: rings
        width: Math.min(184, art.width)
        height: art.height
        anchors.centerIn: parent
        readonly property color accent: art.design.accent
        readonly property color line: art.design.line
        onAccentChanged: requestPaint()
        onLineChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const g = getContext("2d")
            g.reset()
            g.clearRect(0, 0, width, height)
            g.translate(width / 2, height / 2)
            g.rotate(-0.4)
            const radius = Math.min(width * 0.43, height * 0.49)
            const fill = g.createRadialGradient(0, 0, 1, 0, 0, radius)
            fill.addColorStop(0, Qt.alpha(accent, 0.18))
            fill.addColorStop(1, Qt.alpha(accent, 0))
            g.fillStyle = fill
            g.fillRect(-radius, -radius, 2 * radius, 2 * radius)
            g.lineWidth = 1
            for (let ring = 0; ring < 3; ring++) {
                const xRadius = radius * (1 - ring * 0.18)
                const yRadius = xRadius * 0.64
                g.strokeStyle = Qt.alpha(ring === 0 ? accent : line, ring === 0 ? 0.29 : 0.85)
                g.beginPath()
                g.ellipse(-xRadius, -yRadius, 2 * xRadius, 2 * yRadius)
                g.stroke()
            }
        }
    }

    Rectangle {
        id: shell
        width: art.desktopDevice ? Math.min(112, art.width - 9) : 66
        height: art.desktopDevice ? 70 : 118
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: art.desktopDevice ? -5 : 0
        rotation: art.desktopDevice ? 0 : 9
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
                height: art.desktopDevice ? 19 : 37
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 15
                rotation: art.desktopDevice ? -23 : -43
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
                width: 16; height: 4; radius: 2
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
                width: 27; height: 27; radius: 13.5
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
