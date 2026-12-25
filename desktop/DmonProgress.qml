// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

ProgressBar {
    id: bar
    required property var design
    implicitHeight: 6
    padding: 0
    Accessible.name: "Transfer progress"
    background: Rectangle { implicitHeight: 6; radius: 3; color: bar.design.raised }
    contentItem: Item {
        clip: true
        Rectangle {
            id: fill
            property real sweep: 0
            height: parent.height
            radius: 3
            color: bar.design.accent
            width: parent.width * (bar.indeterminate ? 0.3 : bar.visualPosition)
            x: bar.indeterminate ? (parent.width - width) * sweep : 0
            SequentialAnimation on sweep {
                running: bar.indeterminate && bar.visible
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 1; duration: 900; easing.type: Easing.InOutQuad }
                NumberAnimation { from: 1; to: 0; duration: 900; easing.type: Easing.InOutQuad }
            }
        }
    }
}
