// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: row
    required property var design
    required property var transfer
    property bool detailed: false
    readonly property bool running: transfer.state === "running"
    signal cancel()
    Layout.fillWidth: true
    spacing: 11
    implicitHeight: Math.max(42, transferContent.implicitHeight + 6)

    function sizeLabel(size) {
        if (size < 0 || size === undefined) return ""
        if (size >= 1048576) return (size / 1048576).toFixed(1) + " MiB"
        if (size >= 1024) return (size / 1024).toFixed(1) + " KiB"
        return size + " B"
    }
    function summary() {
        const size = sizeLabel(transfer.bytes)
        const direction = transfer.direction === "sent" ? "Desktop → " + transfer.device : transfer.device + " → Desktop"
        const reasons = {destination: "Could not save to the download folder", filename: "Filename rejected", incomplete: "Transfer interrupted"}
        const reason = reasons[transfer.reason]
        return direction + (reason ? " · " + reason : size ? " · " + size : "")
    }

    Rectangle {
        Layout.preferredWidth: 35
        Layout.preferredHeight: 35
        radius: 10
        color: row.design.iconSurface
        DmonIcon {
            anchors.centerIn: parent
            width: 17; height: 17
            glyph: row.transfer.direction === "sent" ? "send" : "receive"
            ink: row.running ? row.design.accent : row.design.muted
        }
    }
    ColumnLayout {
        id: transferContent
        Layout.fillWidth: true
        spacing: 4
        Label { Layout.fillWidth: true; text: row.transfer.name || ""; textFormat: Text.PlainText; elide: Text.ElideRight; font.weight: Font.DemiBold }
        Label { Layout.fillWidth: true; text: row.summary(); textFormat: Text.PlainText; elide: Text.ElideRight; color: row.design.muted; font.pixelSize: 11 }
        ProgressBar {
            visible: row.running
            Layout.fillWidth: true
            indeterminate: visible && row.transfer.progress === undefined
            value: row.transfer.progress === undefined ? 0 : row.transfer.progress
            Accessible.name: "Transfer progress"
        }
    }
    DmonButton {
        visible: row.running
        design: row.design; variant: "outline"; text: "Cancel batch"; implicitHeight: 31
        onClicked: row.cancel()
    }
    Label {
        visible: row.detailed && !row.running
        text: row.transfer.state === "done" ? (row.transfer.direction === "sent" ? "Sent" : "Received")
            : row.transfer.state === "cancelled" ? "Cancelled" : "Failed"
        color: row.transfer.state === "error" ? row.design.danger : row.design.muted
        font.pixelSize: 11
    }
    DmonIcon {
        visible: row.transfer.state === "done"
        glyph: "checkCircle"; ink: row.design.accent; Layout.preferredWidth: 13; Layout.preferredHeight: 13
    }
}
