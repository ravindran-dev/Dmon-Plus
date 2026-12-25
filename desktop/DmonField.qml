// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

TextField {
    id: field
    required property var design
    implicitHeight: 39
    padding: 10
    color: design.foreground
    placeholderTextColor: design.muted
    selectionColor: design.accent
    selectedTextColor: design.accentText
    background: Rectangle {
        radius: 10
        color: field.design.sidebar
        border.color: field.activeFocus ? field.design.accentInk : field.design.line
        border.width: 1
    }
}
