// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

TextField {
    id: field
    required property var design
    implicitHeight: 38
    padding: 10
    color: design.foreground
    placeholderTextColor: design.muted
    selectionColor: design.accent
    selectedTextColor: design.onAccent
    background: Rectangle {
        radius: 8
        color: field.design.sidebar
        border.color: field.activeFocus ? field.design.accent : field.design.line
        border.width: 1
    }
}
