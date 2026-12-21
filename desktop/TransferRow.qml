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
    spacing: 9

    function sizeLabel(size) {
        if (size < 0 || size === undefined) return ""
        if (size >= 1048576) return (size / 1048576).toFixed(1) + " MiB"
        if (size >= 1024) return (size / 1024).toFixed(1) + " KiB"
        return size + " B"
    }
    function summary() {
        const size = sizeLabel(transfer.bytes)
        return (transfer.direction === "sent" ? "Desktop → " + transfer.device : transfer.device + " → Desktop") + (size ? " · " + size : "")
    }

    DmonIcon { glyph: "send"; ink: row.running ? row.design.accent : row.design.muted; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Label { Layout.fillWidth: true; text: row.transfer.name || ""; textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 12 }
        Label { Layout.fillWidth: true; text: row.summary(); textFormat: Text.PlainText; elide: Text.ElideRight; color: row.design.muted; font.pixelSize: 12 }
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
