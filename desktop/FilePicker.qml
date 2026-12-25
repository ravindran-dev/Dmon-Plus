// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel

// Chooses files to send, with a preview, or a folder to save in.
Popup {
    id: picker
    required property var design
    property bool folders: false
    property string heading: "Send files"
    property string acceptText: "Send"
    property var chosenFiles: []
    property url focused: ""
    // Where to begin. Without it, the folder used last or Downloads.
    property string start: ""
    property bool used: false
    readonly property var details: focused.toString() ? localFiles.describe(focused) : ({})
    readonly property bool wide: width >= 760
    signal chosen(var urls)

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(parent.width - 32, 940)
    height: Math.min(parent.height - 32, 660)
    modal: true
    padding: 0
    font: design.font

    function browse(url) {
        search.clear()
        focused = ""
        chosenFiles = []
        model.folder = url
        list.currentIndex = -1
        list.positionViewAtBeginning()
    }
    function up() { if (model.parentFolder.toString()) browse(model.parentFolder) }
    function toggle(url) {
        const key = url.toString()
        chosenFiles = chosenFiles.includes(key) ? chosenFiles.filter(item => item !== key) : chosenFiles.concat([key])
    }
    function pick(index, url, add) {
        list.currentIndex = index
        focused = url
        if (add) toggle(url)
        else chosenFiles = [url.toString()]
    }
    function accept() {
        const urls = folders ? [model.folder] : chosenFiles
        if (urls.length === 0) return
        close()
        chosen(urls)
    }
    function matches(name) { return name.toLowerCase().includes(search.text.trim().toLowerCase()) }
    function crumbs() {
        const parts = decodeURIComponent(model.folder.toString().replace("file://", "")).split("/").filter(part => part)
        const list = [{label: "/", url: "file:///"}]
        let path = "file://"
        for (const part of parts) {
            path += "/" + encodeURIComponent(part)
            list.push({label: part, url: path})
        }
        return list.length > 4 ? [{label: "…", url: list[list.length - 4].url}].concat(list.slice(-3)) : list
    }

    onAboutToShow: {
        const places = localFiles.places()
        if (start) browse("file://" + start.split("/").map(encodeURIComponent).join("/"))
        else browse(used ? model.folder : (places.find(item => item.glyph === "receive") || places[0]).url)
        used = true
    }
    onOpened: list.forceActiveFocus()

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: picker.design.transitionMs }
        NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: picker.design.transitionMs; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 90 } }
    Overlay.modal: Rectangle { color: Qt.alpha("black", 0.55) }
    background: Rectangle { radius: picker.design.radius; color: picker.design.surface; border.width: 1; border.color: picker.design.line }

    FolderListModel {
        id: model
        showDirsFirst: true
        showHidden: false
        showFiles: !picker.folders
        caseSensitive: false
        sortField: newest.selected ? FolderListModel.Time : FolderListModel.Name
        nameFilters: search.text.trim() ? ["*" + search.text.trim().replace(/[\[\]*?\\]/g, "?") + "*"] : []
    }

    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 18
            Layout.bottomMargin: 12
            spacing: 10
            Label { text: picker.heading; font.pixelSize: 19; font.bold: true; Layout.fillWidth: true; Accessible.role: Accessible.Heading }
            DmonField { id: search; design: picker.design; Layout.preferredWidth: 220; Layout.maximumWidth: picker.width * 0.4; placeholderText: "Search this folder"; Keys.onDownPressed: list.forceActiveFocus() }
            DmonButton { design: picker.design; variant: "icon"; glyph: "close"; text: "Close"; onClicked: picker.close() }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: picker.design.hairline }
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: 0
            ColumnLayout {
                visible: picker.width >= 600
                Layout.preferredWidth: 164; Layout.maximumWidth: 164; Layout.fillHeight: true
                Layout.margins: 10
                spacing: 3
                Repeater {
                    model: picker.visible ? localFiles.places() : []
                    delegate: DmonButton {
                        required property var modelData
                        design: picker.design; variant: "nav"; alignLeft: true; Layout.fillWidth: true
                        glyph: modelData.glyph; text: modelData.label
                        selected: model.folder.toString() === modelData.url.toString()
                        onClicked: picker.browse(modelData.url)
                    }
                }
                Item { Layout.fillHeight: true }
            }
            Rectangle { visible: picker.width >= 600; Layout.fillHeight: true; implicitWidth: 1; color: picker.design.hairline }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 0
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 8
                    spacing: 2
                    DmonButton { design: picker.design; variant: "icon"; glyph: "up"; text: "Up one folder"; enabled: model.parentFolder.toString() !== ""; onClicked: picker.up() }
                    Repeater {
                        model: picker.crumbs()
                        delegate: DmonButton {
                            required property var modelData
                            required property int index
                            design: picker.design; variant: "quiet"; implicitHeight: 30; leftPadding: 7
                            Layout.maximumWidth: 150
                            text: modelData.label
                            onClicked: picker.browse(modelData.url)
                        }
                    }
                    Item { Layout.fillWidth: true }
                    DmonButton {
                        id: newest
                        design: picker.design; variant: "outline"; implicitHeight: 30
                        selected: true
                        text: selected ? "Newest first" : "By name"
                        onClicked: selected = !selected
                    }
                }
                ListView {
                    id: list
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Layout.leftMargin: 8; Layout.rightMargin: 4; Layout.bottomMargin: 6
                    clip: true
                    model: model
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { }
                    Accessible.role: Accessible.List
                    Keys.onReturnPressed: if (currentItem) currentItem.open(); else picker.accept()
                    Keys.onEnterPressed: if (currentItem) currentItem.open(); else picker.accept()
                    Keys.onSpacePressed: if (currentItem && !currentItem.fileIsDir) picker.pick(currentIndex, currentItem.fileUrl, true)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Backspace) { picker.up(); event.accepted = true }
                        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                            let next = currentIndex
                            do next += event.key === Qt.Key_Up ? -1 : 1
                            while (next >= 0 && next < count && !picker.matches(model.get(next, "fileName")))
                            if (next >= 0 && next < count) {
                                currentIndex = next
                                if (model.get(next, "fileIsDir")) { picker.focused = ""; picker.chosenFiles = [] }
                                else picker.pick(next, model.get(next, "fileUrl"), false)
                            }
                            event.accepted = true
                        } else if (event.text.length === 1 && /[\w.]/.test(event.text)) { search.forceActiveFocus(); search.insert(search.length, event.text); event.accepted = true }
                    }
                    delegate: Rectangle {
                        id: entry
                        required property int index
                        required property string fileName
                        required property url fileUrl
                        required property bool fileIsDir
                        required property double fileSize
                        required property date fileModified
                        readonly property bool marked: picker.chosenFiles.includes(fileUrl.toString())
                        // The list's own filter leaves folders alone.
                        readonly property bool shown: !fileIsDir || picker.matches(fileName)
                        function open() {
                            if (fileIsDir) picker.browse(fileUrl)
                            else { if (!marked) picker.pick(index, fileUrl, false); picker.accept() }
                        }
                        width: ListView.view.width - 10
                        height: shown ? 54 : 0
                        visible: shown
                        radius: 11
                        color: marked ? picker.design.selectedSurface : area.containsMouse || ListView.isCurrentItem ? picker.design.actionSurface : "transparent"
                        border.width: marked || ListView.isCurrentItem && list.activeFocus ? 1 : 0
                        border.color: marked ? picker.design.accentInk : picker.design.line
                        Accessible.role: Accessible.ListItem
                        Accessible.name: fileName
                        Accessible.selected: marked
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: mouse => {
                                list.forceActiveFocus()
                                if (entry.fileIsDir) picker.browse(entry.fileUrl)
                                else picker.pick(entry.index, entry.fileUrl, (mouse.modifiers & Qt.ControlModifier) !== 0)
                            }
                            onDoubleClicked: if (!entry.fileIsDir) entry.open()
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 10
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 40; Layout.preferredHeight: 40
                                radius: 8
                                clip: true
                                color: picker.design.iconSurface
                                DmonIcon {
                                    visible: thumb.status !== Image.Ready
                                    anchors.centerIn: parent; width: 20; height: 20
                                    glyph: entry.fileIsDir ? "folder" : localFiles.kind(entry.fileName)
                                    ink: entry.fileIsDir ? picker.design.accentInk : picker.design.muted
                                }
                                Image {
                                    id: thumb
                                    anchors.fill: parent; anchors.margins: 2
                                    source: entry.fileIsDir || !entry.shown ? "" : localFiles.preview(entry.fileUrl)
                                    sourceSize: Qt.size(96, 96)
                                    fillMode: Image.PreserveAspectCrop
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Label { Layout.fillWidth: true; text: entry.fileName; textFormat: Text.PlainText; elide: Text.ElideMiddle; font.weight: Font.DemiBold }
                                Label {
                                    Layout.fillWidth: true
                                    text: (entry.fileIsDir ? "" : Qt.locale().formattedDataSize(entry.fileSize, 1) + " · ") + Qt.formatDateTime(entry.fileModified, "d MMM yyyy, HH:mm")
                                    color: picker.design.muted; font.pixelSize: 11; elide: Text.ElideRight
                                }
                            }
                            DmonIcon { visible: entry.fileIsDir; glyph: "chevron"; rotation: -90; ink: picker.design.muted; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
                            Rectangle {
                                visible: !entry.fileIsDir
                                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                radius: 6
                                color: entry.marked ? picker.design.accent : "transparent"
                                border.width: 1; border.color: entry.marked ? picker.design.accent : picker.design.muted
                                DmonIcon { visible: entry.marked; anchors.centerIn: parent; width: 15; height: 15; glyph: "check"; ink: picker.design.accentText }
                                MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: { list.forceActiveFocus(); picker.pick(entry.index, entry.fileUrl, true) } }
                            }
                        }
                    }
                    Label {
                        anchors.centerIn: parent
                        visible: list.contentHeight === 0 && model.status === FolderListModel.Ready
                        text: search.text.trim() ? "Nothing here matches your search." : picker.folders ? "No folders in here." : "This folder is empty."
                        color: picker.design.muted
                    }
                }
            }
            Rectangle { visible: pane.visible; Layout.fillHeight: true; implicitWidth: 1; color: picker.design.hairline }
            ColumnLayout {
                id: pane
                visible: picker.wide && !picker.folders
                Layout.preferredWidth: 270; Layout.maximumWidth: 270; Layout.fillHeight: true
                Layout.margins: 14
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    radius: 12; color: picker.design.sidebar
                    clip: true
                    Image {
                        id: large
                        anchors.fill: parent; anchors.margins: 8
                        source: picker.focused.toString() ? localFiles.preview(picker.focused) : ""
                        sourceSize: Qt.size(640, 640)
                        fillMode: Image.PreserveAspectFit
                    }
                    Text {
                        visible: !!picker.details.text
                        anchors.fill: parent; anchors.margins: 12
                        text: picker.details.text || ""
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        clip: true
                        font.family: picker.design.font.family; font.pixelSize: 10
                        color: picker.design.foreground
                    }
                    ColumnLayout {
                        visible: large.status !== Image.Ready && !picker.details.text
                        anchors.centerIn: parent
                        width: parent.width - 30
                        spacing: 10
                        DmonIcon { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 42; Layout.preferredHeight: 42; glyph: picker.details.name ? localFiles.kind(picker.details.name) : "image"; ink: picker.design.muted }
                        Label {
                            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: picker.design.muted
                            text: large.status === Image.Loading ? "Loading preview…" : picker.details.name ? "No preview for this file" : "Select a file to preview it"
                        }
                    }
                }
                Label { visible: !!picker.details.name; Layout.fillWidth: true; Layout.topMargin: 6; text: picker.details.name || ""; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideRight; font.weight: Font.DemiBold }
                Label { visible: !!picker.details.name; Layout.fillWidth: true; text: (picker.details.type || "") + "\n" + (picker.details.size || "") + " · " + (picker.details.modified || ""); textFormat: Text.PlainText; wrapMode: Text.Wrap; color: picker.design.muted; font.pixelSize: 11 }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: picker.design.hairline }
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 14
            spacing: 10
            Label {
                Layout.fillWidth: true
                color: picker.design.muted; elide: Text.ElideMiddle
                text: picker.folders ? "Save in " + decodeURIComponent(model.folder.toString().replace("file://", ""))
                    : picker.chosenFiles.length > 1 ? picker.chosenFiles.length + " files selected"
                    : picker.chosenFiles.length === 1 ? "1 file selected" : "Tick more than one file to send them together"
            }
            DmonButton { design: picker.design; variant: "outline"; text: "Cancel"; onClicked: picker.close() }
            DmonButton {
                design: picker.design; prominent: true; glyph: picker.folders ? "check" : "send"
                text: picker.acceptText + (picker.chosenFiles.length > 1 ? " " + picker.chosenFiles.length + " files" : "")
                enabled: picker.folders || picker.chosenFiles.length > 0
                onClicked: picker.accept()
            }
        }
    }
}
