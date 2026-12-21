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
    property bool needsPermission: false
    readonly property bool tile: variant === "tile"
    readonly property bool navigation: variant === "nav"
    readonly property bool iconOnly: variant === "icon"
    readonly property bool device: variant === "device"
    readonly property bool hasIconWell: tile || device
    readonly property int iconWellSize: tile ? 38 : 34
    readonly property color primaryInk: !enabled ? design.muted
        : prominent ? design.onAccent : selected && navigation ? design.accent : design.foreground
    readonly property color iconInk: !enabled || needsPermission ? design.muted : prominent ? design.onAccent
        : tile || selected ? design.accent : design.muted
    implicitHeight: tile ? 69 : device ? 58 : navigation ? 37 : iconOnly ? 33 : 39
    implicitWidth: iconOnly ? 30 : contentItem.implicitWidth + leftPadding + rightPadding
    leftPadding: navigation ? 13 : 12
    rightPadding: leftPadding
    topPadding: 4
    bottomPadding: 4
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: detail
    ToolTip.visible: iconOnly && hovered
    ToolTip.delay: 500
    ToolTip.text: text

    contentItem: Item {
        implicitWidth: button.iconOnly ? 16 : label.implicitWidth + label.x
        implicitHeight: button.hasIconWell ? button.iconWellSize : label.implicitHeight

        Rectangle {
            width: button.iconWellSize
            height: width
            anchors.verticalCenter: parent.verticalCenter
            radius: button.tile ? 12 : 10
            visible: button.hasIconWell
            color: button.tile ? button.design.iconSurface : button.design.raised
            border.color: button.design.hairline
            border.width: 1
        }
        DmonIcon {
            id: glyphIcon
            visible: button.glyph.length > 0
            glyph: button.glyph
            ink: button.iconInk
            width: button.tile ? 21 : button.device ? 19 : 16
            height: width
            x: button.hasIconWell ? (button.iconWellSize - width) / 2 : button.iconOnly ? (parent.width - width) / 2 : 0
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            id: label
            visible: !button.iconOnly
            x: button.hasIconWell ? button.iconWellSize + 10 : glyphIcon.visible ? 25 : 0
            width: parent.width - x
            y: sub.visible ? (parent.height - height - sub.height - 3) / 2 : (parent.height - height) / 2
            text: button.text
            textFormat: Text.PlainText
            horizontalAlignment: button.alignLeft || button.tile ? Text.AlignLeft : Text.AlignHCenter
            elide: Text.ElideRight
            font.family: button.design.font.family
            font.pixelSize: button.design.font.pixelSize
            font.weight: button.tile || button.device || button.selected || button.prominent ? Font.DemiBold : Font.Medium
            color: button.primaryInk
        }
        Text {
            id: sub
            visible: button.detail.length > 0
            x: label.x; y: label.y + label.height + 3; width: label.width
            text: button.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: button.design.font.family
            font.pixelSize: 11
            color: button.selected && button.device ? button.design.accent : button.design.muted
        }
    }
    background: Rectangle {
        radius: button.tile ? button.design.radius - 4 : button.device ? 12 : 9
        color: button.prominent && button.enabled ? button.design.accent
            : button.down ? button.design.raised
            : button.selected && button.device ? button.design.selectedSurface
            : button.hovered || button.selected || button.visualFocus ? button.design.raised
            : button.navigation || button.iconOnly || button.variant === "device" || button.variant === "outline" || button.variant === "quiet" ? "transparent"
            : button.design.actionSurface
        border.width: button.visualFocus || button.device && button.selected || button.variant === "outline" || button.tile ? 1 : 0
        border.color: button.visualFocus ? button.design.accent
            : button.hovered || button.device && button.selected ? button.design.line : button.design.hairline
        opacity: button.tile && !button.enabled ? 0.72 : 1
        Rectangle {
            visible: button.navigation && button.selected
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 3; height: 16; radius: 1.5
            color: button.design.accent
        }
        Behavior on color { ColorAnimation { duration: button.design.transitionMs } }
    }
}
