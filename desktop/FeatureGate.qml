// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: gate
    required property var design
    property string glyph: "lock"
    required property string heading
    required property string description
    property string buttonText: ""
    signal activated()

    Layout.fillWidth: true
    implicitHeight: contents.implicitHeight + 40
    radius: design.radius
    color: design.surface
    border.width: 1
    border.color: design.hairline
    RowLayout {
        id: contents
        anchors.fill: parent
        anchors.margins: 20
        spacing: 13
        Rectangle {
            Layout.preferredWidth: 42; Layout.preferredHeight: 42
            Layout.alignment: Qt.AlignTop
            radius: 12; color: gate.design.iconSurface
            DmonIcon { anchors.centerIn: parent; width: 21; height: 21; glyph: gate.glyph; ink: gate.design.accentInk }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            Label { Layout.fillWidth: true; text: gate.heading; textFormat: Text.PlainText; wrapMode: Text.Wrap; font.weight: Font.DemiBold; font.pixelSize: 17 }
            Label { Layout.fillWidth: true; text: gate.description; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: gate.design.muted }
            DmonButton {
                visible: gate.buttonText !== ""
                design: gate.design; text: gate.buttonText; variant: "outline"; glyph: "arrow"; alignLeft: true
                onClicked: gate.activated()
            }
        }
    }
}
