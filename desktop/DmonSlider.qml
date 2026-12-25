// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

Slider {
    id: control
    required property var design
    implicitHeight: 32
    padding: 0
    background: Rectangle {
        y: (control.height - height) / 2
        width: control.width
        height: 6
        radius: 3
        color: control.design.raised
        Rectangle { width: handle.x + handle.width / 2; height: parent.height; radius: 3; color: control.design.accent }
    }
    handle: Rectangle {
        id: handle
        x: control.visualPosition * (control.width - width)
        y: (control.height - height) / 2
        width: 18; height: 18; radius: 9
        color: control.design.accent
        border.width: control.visualFocus ? 2 : 0
        border.color: control.design.foreground
    }
}
