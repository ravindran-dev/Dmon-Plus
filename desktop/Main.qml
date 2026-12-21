// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: window
    width: 940
    height: 750
    minimumWidth: 680
    minimumHeight: 510
    visible: true
    title: "Dmon Plus"
    color: design.background

    SystemPalette { id: systemColors }
    QtObject {
        id: design
        readonly property var colors: plus.theme.colors || ({})
        readonly property color background: colors.bg0 || systemColors.window
        readonly property color sidebar: colors.bg1 || systemColors.base
        readonly property color surface: colors.surface || systemColors.alternateBase
        readonly property color raised: colors.elevated || systemColors.button
        readonly property color line: colors.border || systemColors.mid
        readonly property color foreground: colors.fg || systemColors.windowText
        readonly property color muted: colors.fg2 || systemColors.placeholderText
        readonly property color accent: colors.accent || systemColors.highlight
        readonly property color onAccent: colors.on_accent || systemColors.highlightedText
        readonly property color danger: colors.error || systemColors.windowText
        readonly property font font: Qt.font({family: plus.theme.font || Qt.application.font.family, pixelSize: 13})
        readonly property int spacing: 12
        readonly property int radius: 15
        readonly property int transitionMs: 130
    }
    palette.window: design.background
    palette.base: design.sidebar
    palette.button: design.surface
    palette.windowText: design.foreground
    palette.text: design.foreground
    palette.buttonText: design.foreground
    palette.highlight: design.accent
    palette.highlightedText: design.onAccent
    font: design.font

    readonly property alias designTokens: design
    property string view: "Overview"
    property string selectedId: ""
    property var device: null
    property var permissions: []
    property var messages: []
    property var player: ({})
    property string feedback: ""
    property bool failed: false
    property var openFiles: initialFiles
    property bool hideNotificationContent: true
    readonly property var devices: plus.snapshot.devices || []
    readonly property bool managed: plus.snapshot.managed === true
    readonly property bool ready: !!device && device.isPaired && device.isReachable && managed

    function enabled(plugin) {
        return ready && (device.loaded || []).includes("kdeconnect_" + plugin)
    }
    function updateSelection() {
        device = devices.find(entry => entry.id === selectedId) || null
        if (!device && devices.length > 0) {
            selectDevice((devices.find(entry => entry.isPaired) || devices[0]).id)
        }
    }
    function selectDevice(id) {
        if (selectedId !== id) {
            permissions = []
            messages = []
        }
        selectedId = id
        device = devices.find(entry => entry.id === id) || null
        if (view === "Discover") view = "Overview"
        loadView()
    }
    function showView(page) {
        view = page
        loadView()
    }
    function loadView() {
        if (view === "Settings" && device && device.isPaired && managed)
            plus.action("permissions", selectedId)
        if (view === "Media" && enabled("mprisremote"))
            plus.action("media", selectedId)
        if (view === "Notifications" && enabled("notifications"))
            plus.action("notifications", selectedId)
    }
    function action(verb, args) {
        feedback = ""
        if (args === undefined) plus.action(verb, selectedId)
        else plus.action(verb, selectedId, args)
    }
    function statusOf(entry) {
        if (entry.isPairRequestedByPeer) return "Pairing request"
        if (entry.isPairRequested) return "Pairing pending"
        if (entry.isPaired) return entry.isReachable ? "Connected" : "Offline"
        return entry.isReachable ? "Available to pair" : "Unavailable"
    }
    function bytes(n) {
        if (n >= 1048576) return (n / 1048576).toFixed(1) + " MiB"
        if (n >= 1024) return (n / 1024).toFixed(1) + " KiB"
        return n + " B"
    }
    Connections {
        target: plus
        function onDevicesChanged() {
            window.updateSelection()
            if (!window.enabled("notifications")) window.messages = []
            if (!window.enabled("mprisremote")) window.player = ({})
        }
        function onNotificationsChanged() {
            if (window.view === "Notifications" && window.enabled("notifications")) window.action("notifications")
        }
        function onMediaChanged() {
            if (window.view === "Media" && window.enabled("mprisremote")) window.action("media")
        }
        function onActivity(verb, id, payload, error) {
            if (id.length && id !== window.selectedId) return
            window.failed = error.length > 0
            if (window.failed) {
                window.feedback = error
                return
            }
            if (verb === "permissions") {
                if (Array.isArray(payload)) window.permissions = payload
                else plus.action("permissions", id)
            } else if (verb === "notifications") {
                window.messages = payload || []
            } else if (verb === "media" && payload) {
                window.player = payload
            } else if (verb === "fingerprint") {
                details.body = payload
                details.open()
            } else if (verb === "send") {
                window.openFiles = []
                window.feedback = payload.submitted + " file(s) submitted to the device."
            } else if (verb === "dismiss" || verb === "reply") {
                window.action("notifications")
            } else if (verb === "accept" || verb === "unpair" || verb === "reject") {
                window.permissions = []
                window.messages = []
            } else if (verb === "ping" || verb === "ring" || verb === "clipboard" || verb === "link") {
                window.feedback = "Request sent."
            } else if (verb === "destination") {
                window.feedback = "Download folder saved."
            }
        }
    }

    header: Rectangle {
        color: design.background
        height: 73
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: design.spacing
            Image { source: "qrc:/branding/dmon-plus.svg"; Layout.preferredWidth: 38; Layout.preferredHeight: 38 }
            ColumnLayout {
                spacing: 2
                Label { text: "Dmon Plus"; font.pixelSize: 21; font.bold: true; color: design.foreground }
                Label { text: "Beyond your desktop."; color: design.muted; font.pixelSize: 12 }
            }
            Item { Layout.fillWidth: true }
            DmonButton { design: window.designTokens; text: "Settings"; onClicked: window.showView("Settings") }
        }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 16; height: 1; color: design.line }
    }

    footer: Label {
        text: plus.snapshot.name ? "This desktop  ·  " + plus.snapshot.name : "Dmon Plus"
        leftPadding: 22
        topPadding: 9
        bottomPadding: 13
        color: design.muted
        textFormat: Text.PlainText
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: design.spacing
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 203
            radius: design.radius
            color: design.sidebar
            ScrollView {
                anchors.fill: parent
                anchors.margins: 10
                contentWidth: availableWidth
                ColumnLayout {
                    width: parent.width
                    spacing: 7
                    Label { text: "YOUR DEVICES"; color: design.muted; font.pixelSize: 11; topPadding: 5; bottomPadding: 3 }
                    Repeater {
                        model: window.devices
                        delegate: DmonButton {
                            required property var modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            implicitHeight: 53
                            selected: window.selectedId === modelData.id
                            alignLeft: true
                            leftPadding: 12
                            text: modelData.name + "\n" + window.statusOf(modelData)
                            onClicked: window.selectDevice(modelData.id)
                        }
                    }
                    DmonButton { design: window.designTokens; Layout.fillWidth: true; leftPadding: 12; alignLeft: true; text: "+  Pair device"; selected: window.view === "Discover"; onClicked: { window.showView("Discover"); plus.action("discover", "") } }
                    Item { Layout.preferredHeight: 12 }
                    Repeater {
                        model: ["Overview", "Transfers", "Messages", "Notifications", "Media", "Settings"]
                        delegate: DmonButton {
                            required property string modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            alignLeft: true
                            leftPadding: 12
                            selected: window.view === modelData
                            text: modelData
                            onClicked: window.showView(modelData)
                        }
                    }
                }
            }
        }

        ScrollView {
            id: content
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            ColumnLayout {
                width: content.availableWidth
                spacing: design.spacing

                Label {
                    Layout.fillWidth: true
                    visible: String(plus.snapshot.error || "").length > 0
                    color: design.danger
                    text: plus.snapshot.error || ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }
                Label {
                    Layout.fillWidth: true
                    visible: !window.managed && !plus.snapshot.error && plus.snapshot.name !== undefined
                    color: design.muted
                    text: "Stock KDE Connect is running. Start the Dmon Plus backend to enable pairing and sharing."
                    wrapMode: Text.Wrap
                }
                Label {
                    Layout.fillWidth: true
                    visible: window.feedback.length > 0
                    color: window.failed ? design.danger : design.accent
                    text: window.feedback
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Accessible.role: Accessible.AlertMessage
                }
                Rectangle {
                    visible: window.view === "Overview" && !!window.device
                    Layout.fillWidth: true
                    implicitHeight: summary.implicitHeight + 36
                    color: design.surface
                    radius: design.radius
                    RowLayout {
                        id: summary
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 22
                        Rectangle {
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 105
                            radius: 12
                            color: design.sidebar
                            border.width: 2
                            border.color: design.line
                            Rectangle { anchors.top: parent.top; anchors.topMargin: 7; anchors.horizontalCenter: parent.horizontalCenter; width: 23; height: 3; radius: 2; color: design.line }
                            Label { anchors.centerIn: parent; text: window.device && window.device.isReachable ? "●" : "○"; color: design.accent; font.pixelSize: 26 }
                            Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 7; anchors.horizontalCenter: parent.horizontalCenter; width: 23; height: 3; radius: 2; color: design.muted }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Label { text: window.device && window.device.isPaired ? "TRUSTED DEVICE" : "DEVICE DISCOVERY"; color: design.accent; font.pixelSize: 10 }
                            Label { Layout.fillWidth: true; text: window.device?.name || ""; textFormat: Text.PlainText; elide: Text.ElideRight; font.bold: true; font.pixelSize: 23 }
                            Label { text: window.device ? window.statusOf(window.device) : ""; color: design.muted }
                            Label { visible: window.device?.battery !== undefined; text: visible ? window.device.battery + "% battery" + (window.device.charging ? "  ·  Charging" : "") : ""; color: design.foreground }
                            Label { visible: window.device?.isPaired === true && window.device?.isReachable === true; text: "Encrypted connection"; color: design.muted }
                            Label {
                                visible: !!window.device && !!window.device.verificationKey && (window.device.isPairRequested || window.device.isPairRequestedByPeer)
                                text: visible ? "Compare on both devices  ·  " + window.device.verificationKey : ""
                                color: design.accent
                                font.bold: true
                            }
                            RowLayout {
                                visible: !!window.device && !window.device.isPaired
                                DmonButton {
                                    design: window.designTokens; prominent: true
                                    visible: window.device?.isPairRequested !== true || window.device?.isPairRequestedByPeer === true
                                    enabled: window.managed && (window.device?.isReachable === true) && (window.device?.isPairRequestedByPeer !== true || !!window.device?.verificationKey)
                                    text: window.device?.isPairRequestedByPeer ? "Codes match · Accept" : "Request pairing"
                                    onClicked: window.device.isPairRequestedByPeer ? window.action("accept", [window.device.verificationKey]) : window.action("pair")
                                }
                                DmonButton { design: window.designTokens; visible: window.device?.isPairRequested || window.device?.isPairRequestedByPeer || false; text: "Cancel"; onClicked: window.action("reject") }
                            }
                        }
                    }
                }
                Label {
                    visible: window.view === "Overview" && !window.device
                    text: "Connect your phone"; font.bold: true; font.pixelSize: 25
                }
                Label {
                    visible: window.view === "Overview" && !window.device
                    Layout.fillWidth: true; wrapMode: Text.Wrap; color: design.muted
                    text: "Open Dmon Plus on Android and join the same network to find nearby devices."
                }
                DmonButton { design: window.designTokens; visible: window.view === "Overview" && !window.device; text: "Discover devices"; prominent: true; onClicked: { window.showView("Discover"); plus.action("discover", "") } }

                Label { visible: window.view === "Overview" && window.device?.isPaired === true; text: "Quick actions"; font.bold: true }
                GridLayout {
                    visible: window.view === "Overview" && window.device?.isPaired === true
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8
                    Repeater {
                        model: [
                            {name:"Send files", icon:"↥", plugin:"share", verb:"files"},
                            {name:"Clipboard", icon:"▤", plugin:"clipboard", verb:"clipboard"},
                            {name:"Find phone", icon:"◉", plugin:"findmyphone", verb:"ring"},
                            {name:"Notifications", icon:"◌", plugin:"notifications", verb:"Notifications"},
                            {name:"Browse files", icon:"▱", plugin:"sftp", verb:"browse"},
                            {name:"Send link", icon:"↗", plugin:"share", verb:"link"}
                        ]
                        delegate: DmonButton {
                            required property var modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            Layout.preferredHeight: 66
                            enabled: window.enabled(modelData.plugin)
                            text: modelData.icon + "\n" + modelData.name
                            onClicked: {
                                switch (modelData.verb) {
                                case "files": files.open(); break
                                case "link": link.open(); break
                                case "clipboard": plus.sendClipboard(window.selectedId); break
                                case "Notifications": window.showView("Notifications"); break
                                default: window.action(modelData.verb)
                                }
                            }
                        }
                    }
                }
                DmonButton {
                    design: window.designTokens
                    visible: window.view === "Overview" && window.openFiles.length > 0
                    enabled: window.enabled("share")
                    text: "Send " + window.openFiles.length + " selected file(s) to " + (window.device?.name || "a device")
                    onClicked: window.action("send", window.openFiles)
                }
                Rectangle {
                    visible: window.view === "Overview" && window.device?.isPaired === true
                    Layout.fillWidth: true; implicitHeight: 53; radius: design.radius; color: design.surface
                    DropArea {
                        anchors.fill: parent
                        enabled: window.enabled("share")
                        onDropped: drop => { if (drop.hasUrls) { plus.sendFiles(window.selectedId, drop.urls); drop.acceptProposedAction() } }
                    }
                    Label { anchors.centerIn: parent; text: window.enabled("share") ? "Drop files here to send" : "Enable file sharing in device permissions"; color: design.muted }
                }

                ColumnLayout {
                    visible: window.view === "Transfers" || (window.view === "Overview" && window.device?.isPaired === true)
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: window.view === "Transfers" ? "Transfer history" : "Recent transfers"; font.pixelSize: 17; font.bold: true }
                        Item { Layout.fillWidth: true }
                        DmonButton { design: window.designTokens; visible: window.view !== "Transfers"; text: "View all"; onClicked: window.showView("Transfers") }
                    }
                    Label { visible: plus.transfers.length === 0; text: "Received files will appear here."; color: design.muted }
                    Repeater {
                        model: window.view === "Transfers" ? plus.transfers : plus.transfers.slice(0, 4)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: 54; color: design.surface; radius: design.radius - 4
                            Column {
                                anchors.verticalCenter: parent.verticalCenter; x: 14; width: parent.width - 26; spacing: 3
                                Label { width: parent.width; text: modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight; font.bold: true }
                                Label { width: parent.width; text: modelData.device + "  ·  " + modelData.state + (modelData.state === "done" ? "  ·  " + window.bytes(modelData.bytes) : ""); textFormat: Text.PlainText; elide: Text.ElideRight; color: design.muted }
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: window.view === "Discover"
                    Layout.fillWidth: true
                    Label { text: "Discover devices"; font.pixelSize: 22; font.bold: true }
                    Label { Layout.fillWidth: true; text: "Choose a device in the sidebar or add an address on your network."; color: design.muted; wrapMode: Text.Wrap }
                    RowLayout {
                        TextField { id: address; Layout.fillWidth: true; placeholderText: "Device IP address"; onAccepted: plus.action("address", "", [text.trim()]) }
                        DmonButton { design: window.designTokens; text: "Add address"; enabled: address.text.trim().length > 0; onClicked: plus.action("address", "", [address.text.trim()]) }
                        DmonButton { design: window.designTokens; text: "Refresh"; onClicked: plus.action("discover", "") }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Messages"
                    Layout.fillWidth: true
                    Label { text: "Messages"; font.pixelSize: 22; font.bold: true }
                    Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: design.muted; text: "Use KDE Connect Messages with SMS access enabled for this device." }
                    DmonButton { design: window.designTokens; text: "Open Messages"; enabled: window.enabled("sms"); onClicked: plus.openMessages(window.selectedId) }
                }
                ColumnLayout {
                    visible: window.view === "Notifications"
                    Layout.fillWidth: true
                    Label { text: "Notifications"; font.pixelSize: 22; font.bold: true }
                    Label { visible: !window.enabled("notifications"); Layout.fillWidth: true; wrapMode: Text.Wrap; color: design.muted; text: "Enable phone notifications for this connected device and grant notification access on Android." }
                    CheckBox { visible: window.enabled("notifications"); checked: window.hideNotificationContent; text: "Hide notification contents"; onToggled: window.hideNotificationContent = checked }
                    Label { visible: window.enabled("notifications") && window.messages.length === 0; text: "No active notifications."; color: design.muted }
                    Repeater {
                        model: window.view === "Notifications" ? window.messages : []
                        delegate: Rectangle {
                            id: notificationCard
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: row.implicitHeight + 18; radius: design.radius; color: design.surface
                            RowLayout {
                                id: row
                                anchors.fill: parent; anchors.margins: 9
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { text: notificationCard.modelData.appName || "Phone notification"; textFormat: Text.PlainText; font.bold: true }
                                    Label { visible: !window.hideNotificationContent; Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: notificationCard.modelData.title || "" }
                                    Label { visible: !window.hideNotificationContent; Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: notificationCard.modelData.text || notificationCard.modelData.ticker || ""; color: design.muted }
                                }
                                DmonButton { design: window.designTokens; visible: !!notificationCard.modelData.replyId; text: "Reply"; onClicked: { response.notificationId = notificationCard.modelData.id; response.open() } }
                                DmonButton { design: window.designTokens; visible: notificationCard.modelData.dismissable === true; text: "Dismiss"; onClicked: window.action("dismiss", [notificationCard.modelData.id]) }
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Media"
                    Layout.fillWidth: true
                    Label { text: "Phone media"; font.pixelSize: 22; font.bold: true }
                    Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; color: design.muted
                        text: !window.enabled("mprisremote") ? "Enable phone media control for this device and grant the required access on Android."
                            : !(window.player.playerList || []).length ? "Play something on your phone to see its player here." : ""
                        visible: text !== ""
                    }
                    RowLayout {
                        visible: window.enabled("mprisremote")
                        ComboBox {
                            Layout.fillWidth: true
                            model: window.player.playerList || []
                            currentIndex: (window.player.playerList || []).indexOf(window.player.player || "")
                            onActivated: window.action("media", ["player", currentText])
                        }
                        DmonButton { design: window.designTokens; text: "Refresh players"; onClicked: window.action("media", ["refresh"]) }
                    }
                    Label { visible: !!window.player.title; text: window.player.title || ""; textFormat: Text.PlainText; font.bold: true }
                    Label { visible: !!window.player.artist; text: [window.player.artist, window.player.album].filter(value => !!value).join(" · "); textFormat: Text.PlainText; color: design.muted }
                    RowLayout {
                        visible: !!window.player.player
                        DmonButton { design: window.designTokens; text: "Previous"; onClicked: window.action("media", ["Previous"]) }
                        DmonButton { design: window.designTokens; text: window.player.isPlaying ? "Pause" : "Play"; onClicked: window.action("media", [text]) }
                        DmonButton { design: window.designTokens; text: "Next"; onClicked: window.action("media", ["Next"]) }
                    }
                    Slider {
                        visible: window.player.canSeek === true && (window.player.length || 0) > 0
                        Layout.fillWidth: true
                        from: 0; to: window.player.length || 1; value: window.player.position || 0
                        Accessible.name: "Playback position"
                        onPressedChanged: if (!pressed && visible) window.action("media", ["position", Math.round(value).toString()])
                    }
                    RowLayout {
                        visible: !!window.player.player && window.player.volume !== undefined
                        Label { text: "Volume" }
                        Slider {
                            Layout.fillWidth: true; from: 0; to: 100; value: window.player.volume || 0
                            Accessible.name: "Phone volume"
                            onPressedChanged: if (!pressed && visible) window.action("media", ["volume", Math.round(value).toString()])
                        }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Settings"
                    Layout.fillWidth: true
                    Label { text: "Device permissions"; font.pixelSize: 22; font.bold: true }
                    Label { visible: !window.device?.isPaired; text: "Pair a device to manage its permissions."; color: design.muted }
                    Repeater {
                        model: window.view === "Settings" ? window.permissions.filter(entry => entry.available) : []
                        delegate: CheckBox {
                            required property var modelData
                            text: modelData.label
                            checked: modelData.enabled
                            onToggled: window.action("permissions", [modelData.key, checked ? "on" : "off"])
                        }
                    }
                    DmonButton { design: window.designTokens; visible: window.enabled("share"); text: "Set download folder"; onClicked: folder.open() }
                    DmonButton { design: window.designTokens; visible: window.device?.isReachable === true; text: "Certificate fingerprints"; onClicked: window.action("fingerprint") }
                    DmonButton { design: window.designTokens; visible: window.device?.isPaired === true; text: "Unpair device"; onClicked: unpair.open() }
                }
            }
        }
    }

    FileDialog { id: files; title: "Send files"; fileMode: FileDialog.OpenFiles; onAccepted: plus.sendFiles(window.selectedId, selectedFiles) }
    FolderDialog { id: folder; title: "Choose download folder"; onAccepted: plus.setDestination(window.selectedId, selectedFolder) }
    Dialog {
        id: link; title: "Send a link"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Ok | Dialog.Cancel
        TextField { id: url; width: 330; placeholderText: "https://" }
        onOpened: { url.text = ""; url.forceActiveFocus() }
        onAccepted: window.action("link", [url.text.trim()])
    }
    Dialog {
        id: response; property string notificationId; title: "Reply"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Ok | Dialog.Cancel
        TextField { id: replyText; width: 330; placeholderText: "Message" }
        onOpened: { replyText.text = ""; replyText.forceActiveFocus() }
        onAccepted: window.action("reply", [notificationId, replyText.text])
    }
    Dialog { id: details; property string body; title: "Certificate fingerprints"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Close; Label { width: 420; wrapMode: Text.WrapAnywhere; text: details.body; textFormat: Text.PlainText } }
    Dialog { id: unpair; title: "Unpair device?"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Ok | Dialog.Cancel; Label { text: "Trust will be revoked for this device." } onAccepted: window.action("unpair") }
}
