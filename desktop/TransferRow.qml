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
    signal opened()
    Layout.fillWidth: true
    spacing: 14
    implicitHeight: Math.max(42, transferContent.implicitHeight + 6)

    function sizeLabel(size) {
        if (size === undefined || size < 0 || size === 0 && transfer.state !== "done") return ""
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

    DmonIcon {
        Layout.preferredWidth: 19; Layout.preferredHeight: 19
        glyph: row.transfer.direction === "sent" ? "send" : "receive"
        ink: row.running ? row.design.accentInk : row.design.muted
    }
    ColumnLayout {
        id: transferContent
        Layout.fillWidth: true
        spacing: 4
        Label { Layout.fillWidth: true; text: row.transfer.name || ""; textFormat: Text.PlainText; elide: Text.ElideRight; font.weight: Font.DemiBold }
        Label { Layout.fillWidth: true; text: row.summary(); textFormat: Text.PlainText; elide: Text.ElideRight; color: row.design.muted; font.pixelSize: 11 }
        DmonProgress {
            design: row.design
            visible: row.running
            Layout.fillWidth: true
            indeterminate: visible && row.transfer.progress === undefined
            value: row.transfer.progress === undefined ? 0 : row.transfer.progress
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
        color: row.transfer.state === "error" ? row.design.dangerInk : row.design.muted
        font.pixelSize: 11
    }
    DmonButton {
        visible: row.transfer.state === "done" && row.transfer.direction === "received" && !!row.transfer.id
        design: row.design; variant: "outline"; text: "Open"; implicitHeight: 31
        Accessible.name: "Open " + (row.transfer.name || "file")
        onClicked: row.opened()
    }
    DmonIcon {
        visible: row.transfer.state === "done"
        glyph: "checkCircle"; ink: row.design.accentInk; Layout.preferredWidth: 13; Layout.preferredHeight: 13
    }
}
