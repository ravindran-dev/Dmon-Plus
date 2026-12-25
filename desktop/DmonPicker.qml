// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

ComboBox {
    id: control
    required property var design
    implicitHeight: 42
    leftPadding: 14
    rightPadding: 40
    contentItem: Text {
        text: control.displayText
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        font: control.font
        color: control.design.foreground
    }
    indicator: DmonIcon {
        x: control.width - width - 14
        anchors.verticalCenter: parent.verticalCenter
        width: 16; height: 16
        glyph: "chevron"
        ink: control.design.muted
    }
    background: Rectangle {
        radius: 10
        color: control.hovered ? control.design.raised : control.design.surface
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? control.design.accentInk : control.design.hairline
    }
    delegate: ItemDelegate {
        id: option
        required property var modelData
        required property int index
        width: ListView.view.width
        height: 38
        highlighted: control.highlightedIndex === index
        contentItem: Text {
            text: option.modelData
            textFormat: Text.PlainText
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            font: control.font
            color: control.design.foreground
        }
        background: Rectangle { radius: 8; color: option.highlighted ? control.design.raised : "transparent" }
    }
    popup: Popup {
        y: control.height + 4
        width: control.width
        implicitHeight: Math.min(contentItem.implicitHeight + 12, 260)
        padding: 6
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
        }
        background: Rectangle { radius: 12; color: control.design.surface; border.width: 1; border.color: control.design.line }
    }
}
