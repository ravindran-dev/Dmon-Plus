// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: row
    required property var design
    required property var entry
    property bool last: false
    signal activated()

    Layout.fillWidth: true
    implicitHeight: entry.running ? 56 : 46

    RowLayout {
        anchors.fill: parent
        spacing: 14
        Label {
            Layout.preferredWidth: 52
            text: row.entry.when
            color: row.entry.running ? row.design.accentInk : row.design.muted
            font.weight: row.entry.running ? Font.DemiBold : Font.Normal
        }
        DmonIcon {
            Layout.preferredWidth: 18; Layout.preferredHeight: 18
            glyph: row.entry.glyph
            ink: row.entry.failed ? row.design.dangerInk : row.entry.running ? row.design.accentInk : row.design.muted
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth + 1
                    text: row.entry.title
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: Math.min(implicitWidth, row.width * 0.25)
                    text: row.entry.detail
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: row.entry.failed ? row.design.dangerInk : row.design.muted
                }
            }
            DmonProgress {
                visible: row.entry.running === true
                design: row.design
                Layout.fillWidth: true
                indeterminate: visible && row.entry.progress === undefined
                value: row.entry.progress || 0
            }
        }
        DmonButton {
            visible: row.entry.button !== ""
            design: row.design
            variant: "outline"
            implicitHeight: 32
            text: row.entry.button
            Accessible.name: row.entry.button + ", " + row.entry.title
            onClicked: row.activated()
        }
    }
    Rectangle {
        visible: !row.last
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 1
        color: row.design.hairline
    }
}
