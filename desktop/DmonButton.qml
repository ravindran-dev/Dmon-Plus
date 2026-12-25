// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls

Button {
    id: button
    required property var design
    property string glyph: ""
    property string detail: ""
    property string variant: "standard"
    property string badge: ""
    property bool online: false
    property bool selected: false
    property bool prominent: false
    property bool alignLeft: false
    property bool needsPermission: false
    readonly property bool tile: variant === "tile"
    readonly property bool navigation: variant === "nav"
    readonly property bool iconOnly: variant === "icon"
    readonly property bool device: variant === "device"
    readonly property bool hasIconWell: tile
    readonly property int iconWellSize: 38
    readonly property int glyphSize: tile || device ? 21 : navigation ? 17 : 16
    readonly property color primaryInk: !enabled ? design.muted
        : prominent ? design.accentText : navigation && !selected ? design.muted : design.foreground
    readonly property color iconInk: !enabled || needsPermission ? design.muted : prominent ? design.accentText
        : tile || selected || online ? design.accentInk : design.muted
    implicitHeight: tile ? 69 : device ? 62 : navigation ? 38 : iconOnly ? 32 : 39
    implicitWidth: iconOnly ? 32 : contentItem.implicitWidth + leftPadding + rightPadding
    leftPadding: iconOnly ? 8 : 12
    rightPadding: leftPadding
    topPadding: 4
    bottomPadding: 4
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: [detail, badge].filter(value => value !== "").join(", ")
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
            radius: 12
            visible: button.hasIconWell
            color: button.design.iconSurface
            border.color: button.design.hairline
            border.width: 1
        }
        DmonIcon {
            id: glyphIcon
            visible: button.glyph.length > 0
            glyph: button.glyph
            ink: button.iconInk
            width: button.glyphSize
            height: width
            x: button.hasIconWell ? (button.iconWellSize - width) / 2 : button.iconOnly ? (parent.width - width) / 2 : 0
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            id: label
            visible: !button.iconOnly
            x: button.hasIconWell ? button.iconWellSize + 10 : glyphIcon.visible ? button.glyphSize + (button.device || button.navigation ? 12 : 9) : 0
            width: parent.width - x - (badgeText.visible ? badgeText.implicitWidth + 8 : 0)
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
            color: button.online ? button.design.accentInk : button.design.muted
        }
        Text {
            id: badgeText
            visible: button.badge.length > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: button.badge
            textFormat: Text.PlainText
            font.family: button.design.font.family
            font.pixelSize: button.device ? 13 : 12
            font.weight: button.device ? Font.Bold : Font.DemiBold
            color: button.selected || !button.device ? button.design.foreground : button.design.muted
        }
    }
    background: Rectangle {
        radius: button.tile ? button.design.radius - 4 : button.device ? 12 : button.iconOnly ? 9 : 10
        color: button.prominent && button.enabled ? button.design.accent
            : button.down ? button.design.raised
            : button.hovered || button.selected || button.visualFocus ? button.design.raised
            : button.navigation || button.iconOnly || button.variant === "device" || button.variant === "outline" || button.variant === "quiet" ? "transparent"
            : button.design.actionSurface
        border.width: button.visualFocus || button.variant === "outline" || button.tile ? 1 : 0
        border.color: button.visualFocus ? button.design.accentInk
            : button.hovered ? button.design.line : button.design.hairline
        opacity: button.tile && !button.enabled ? 0.72 : 1
        Behavior on color { ColorAnimation { duration: button.design.transitionMs } }
    }
}
