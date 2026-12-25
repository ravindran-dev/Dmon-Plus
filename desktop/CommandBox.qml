// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: box
    required property var design
    property var commands: []
    property string deviceName: ""
    property bool dropActive: false
    property int current: 0
    readonly property bool compact: width < 520
    readonly property string query: input.text.trim()
    readonly property var matches: {
        if (/^(https?:\/\/|www\.)\S+$/i.test(query)) {
            const base = commands.find(entry => entry.key === "link")
            return base ? [Object.assign({}, base, {
                detail: base.available ? query : base.detail,
                payload: /^www\./i.test(query) ? "https://" + query : query
            })] : []
        }
        if (query === "") return commands.filter(entry => entry.primary)
        const words = query.toLowerCase().split(/\s+/)
        return commands.filter(entry => {
            const text = (entry.title + " " + (entry.keywords || "")).toLowerCase()
            return words.every(word => text.includes(word))
        })
    }
    signal triggered(var command)

    function focusInput() { input.forceActiveFocus() }
    function run(command) {
        if (!command || (!command.available && !command.needsPermission)) return
        input.clear()
        box.triggered(command)
    }
    function move(step) {
        if (matches.length) current = (current + step + matches.length) % matches.length
    }
    onQueryChanged: current = 0
    onMatchesChanged: if (current >= matches.length) current = 0

    implicitHeight: contents.implicitHeight + 12
    radius: design.radius
    color: dropActive ? design.selectedSurface : design.surface
    border.width: dropActive ? 2 : 1.65
    border.color: design.accentInk

    ColumnLayout {
        id: contents
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.margins: 6
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            Layout.leftMargin: 16
            Layout.rightMargin: 10
            spacing: 12
            Label {
                text: ">"
                color: box.design.accentInk
                font.pixelSize: 16
                font.bold: true
                Accessible.ignored: true
            }
            TextField {
                id: input
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 0
                verticalAlignment: TextInput.AlignVCenter
                background: null
                font.pixelSize: box.compact ? 13 : 15
                color: box.design.foreground
                selectionColor: box.design.accent
                selectedTextColor: box.design.accentText
                Accessible.name: "Command"
                Keys.onUpPressed: box.move(-1)
                Keys.onDownPressed: box.move(1)
                Keys.onEscapePressed: clear()
                onAccepted: box.run(box.matches[box.current])

                // Drawn here so that a long hint is shortened in a narrow window.
                Text {
                    anchors.fill: parent
                    visible: input.text === "" && input.preeditText === ""
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: box.dropActive ? "Drop to send to " + box.deviceName : "Drop files, paste a link, or type a command"
                    textFormat: Text.PlainText
                    font: input.font
                    color: box.dropActive ? box.design.foreground : box.design.muted
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.bottomMargin: 6; implicitHeight: 1; color: box.design.line }
        Label {
            visible: box.matches.length === 0
            Layout.fillWidth: true
            Layout.margins: 14
            text: "No command matches. Press Esc to see them all."
            color: box.design.muted
            wrapMode: Text.Wrap
        }
        Repeater {
            model: box.matches
            delegate: AbstractButton {
                id: row
                required property var modelData
                required property int index
                readonly property bool usable: modelData.available || modelData.needsPermission === true
                readonly property bool active: index === box.current && modelData.available
                readonly property color ink: active ? box.design.accentText : modelData.available ? box.design.foreground : box.design.muted
                readonly property color quietInk: active ? box.design.accentText : box.design.muted
                Layout.fillWidth: true
                implicitHeight: index === 0 ? 50 : 42
                enabled: usable
                focusPolicy: Qt.TabFocus
                text: modelData.title
                Accessible.name: text
                Accessible.description: modelData.detail || ""
                onHoveredChanged: if (hovered) box.current = index
                onActiveFocusChanged: if (activeFocus) box.current = index
                onClicked: box.run(modelData)
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
                background: Rectangle {
                    radius: 12
                    color: row.active ? box.design.accent : row.index === box.current && row.usable ? box.design.raised : "transparent"
                    border.width: row.visualFocus ? 2 : 0
                    border.color: row.active ? box.design.foreground : box.design.accentInk
                }
                contentItem: RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14
                    DmonIcon { glyph: row.modelData.glyph; ink: row.ink; Layout.preferredWidth: 19; Layout.preferredHeight: 19 }
                    Label {
                        Layout.preferredWidth: box.compact ? -1 : 168
                        Layout.fillWidth: box.compact
                        text: row.text
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: row.ink
                        font.weight: row.active ? Font.Bold : Font.DemiBold
                    }
                    Label {
                        visible: !box.compact || !row.modelData.available
                        Layout.fillWidth: !box.compact
                        Layout.preferredWidth: box.compact ? -1 : 1
                        text: row.modelData.detail || ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: row.quietInk
                        font.pixelSize: box.compact ? 12 : 13
                    }
                    Label {
                        visible: text !== "" && row.modelData.available
                        text: row.active ? "Enter" : row.modelData.shortcut || ""
                        color: row.quietInk
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
