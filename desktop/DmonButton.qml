// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

Button {
    id: button
    required property var design
    property bool selected: false
    property bool prominent: false
    property bool alignLeft: false
    implicitHeight: 38
    focusPolicy: Qt.StrongFocus
    contentItem: Text {
        text: button.text
        textFormat: Text.PlainText
        horizontalAlignment: button.alignLeft ? Text.AlignLeft : Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        font: button.design.font
        color: !button.enabled ? button.design.muted : button.prominent ? button.design.onAccent : button.selected ? button.design.accent : button.design.foreground
    }
    background: Rectangle {
        radius: button.design.radius - 4
        color: button.prominent && button.enabled ? button.design.accent
            : button.down || button.hovered || button.selected ? button.design.raised : button.design.surface
        border.width: button.visualFocus || button.selected ? 1 : 0
        border.color: button.design.accent
        Behavior on color { ColorAnimation { duration: button.design.transitionMs } }
    }
}
