// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

Button {
    id: button
    required property var design
    property string glyph: ""
    property string detail: ""
    property string variant: "standard"
    property bool selected: false
    property bool prominent: false
    property bool alignLeft: false
    readonly property bool tile: variant === "tile"
    readonly property bool navigation: variant === "nav"
    readonly property bool iconOnly: variant === "icon"
    readonly property color primaryInk: !enabled ? design.muted
        : prominent ? design.onAccent : selected && navigation ? design.accent : design.foreground
    readonly property color iconInk: !enabled ? design.muted : prominent ? design.onAccent
        : tile || selected ? design.accent : design.muted
    implicitHeight: tile ? 61 : navigation ? 31 : iconOnly ? 29 : 38
    implicitWidth: iconOnly ? 30 : contentItem.implicitWidth + leftPadding + rightPadding
    leftPadding: alignLeft ? 9 : 12
    rightPadding: leftPadding
    topPadding: 4
    bottomPadding: 4
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: detail

    contentItem: Item {
        implicitWidth: button.iconOnly ? 15 : label.implicitWidth + (glyphIcon.visible && !button.tile ? 23 : 0)
        implicitHeight: button.tile ? 42 : label.implicitHeight + (sub.visible ? sub.implicitHeight + 2 : 0)

        DmonIcon {
            id: glyphIcon
            visible: button.glyph.length > 0
            glyph: button.glyph
            ink: button.iconInk
            width: button.tile ? 19 : 14
            height: width
            x: button.tile || button.iconOnly ? (parent.width - width) / 2 : 0
            y: button.tile ? 6 : (parent.height - height) / 2
        }
        Text {
            id: label
            visible: !button.iconOnly
            x: glyphIcon.visible && !button.tile ? 22 : 0
            width: parent.width - x
            y: button.tile ? parent.height - height - 7 : sub.visible ? (parent.height - height - sub.height - 2) / 2 : (parent.height - height) / 2
            text: button.text
            textFormat: Text.PlainText
            horizontalAlignment: button.alignLeft ? Text.AlignLeft : Text.AlignHCenter
            elide: Text.ElideRight
            font.family: button.design.font.family
            font.pixelSize: button.tile || button.navigation ? 11 : 12
            color: button.primaryInk
        }
        Text {
            id: sub
            visible: button.detail.length > 0
            x: label.x; y: label.y + label.height + 2; width: label.width
            text: button.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: button.design.font.family
            font.pixelSize: 11
            color: button.selected ? button.design.accent : button.design.muted
        }
    }
    background: Rectangle {
        radius: button.tile ? button.design.radius - 3 : 7
        color: button.prominent && button.enabled ? button.design.accent
            : button.down ? button.design.raised
            : button.selected && button.variant === "device" ? Qt.tint(button.design.sidebar, Qt.alpha(button.design.accent, 0.11))
            : button.hovered || button.selected || button.visualFocus ? button.design.raised
            : button.navigation || button.iconOnly || button.variant === "device" || button.variant === "outline" || button.variant === "quiet" ? "transparent"
            : button.design.actionSurface
        border.width: button.visualFocus || (button.selected && button.variant === "device") || button.variant === "outline" ? 1 : 0
        border.color: button.variant === "outline" && !button.visualFocus ? button.design.line : button.design.accent
        opacity: button.tile && !button.enabled ? 0.75 : 1
        Behavior on color { ColorAnimation { duration: button.design.transitionMs } }
    }
}
