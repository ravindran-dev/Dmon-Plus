// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore as Core

ApplicationWindow {
    id: window
    width: 970
    height: 784
    minimumWidth: 660
    minimumHeight: 510
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    title: "Dmon Plus"
    color: design.background

    SystemPalette { id: systemColors }
    Core.Settings {
        id: appearance
        category: "appearance"
        property bool referencePalette: false
        property bool hideNotificationContent: true
    }
    QtObject {
        id: design
        readonly property var reference: ({bg0: "#0B0E10", bg1: "#12171C", surface: "#151B21", action: "#181E25",
            elevated: "#222932", border: "#323C46", fg: "#EEF0F2", fg2: "#B3BEC8", accent: "#C0F84C",
            on_accent: "#172106", error: "#FFAAA5"})
        readonly property var colors: appearance.referencePalette ? reference : plus.theme.colors || ({})
        readonly property color background: colors.bg0 || systemColors.window
        readonly property color sidebar: colors.bg1 || systemColors.base
        readonly property color surface: colors.surface || systemColors.alternateBase
        readonly property color actionSurface: colors.action || Qt.tint(surface, Qt.alpha(raised, 0.24))
        readonly property color raised: colors.elevated || systemColors.button
        readonly property color line: colors.border || systemColors.mid
        readonly property color foreground: colors.fg || systemColors.windowText
        readonly property color muted: colors.fg2 || systemColors.placeholderText
        readonly property color accent: colors.accent || systemColors.highlight
        readonly property color onAccent: colors.on_accent || systemColors.highlightedText
        readonly property color danger: colors.error || systemColors.windowText
        readonly property color hairline: Qt.tint(surface, Qt.alpha(line, 0.58))
        readonly property color iconSurface: Qt.tint(raised, Qt.alpha(accent, 0.065))
        readonly property color selectedSurface: Qt.tint(raised, Qt.alpha(accent, 0.09))
        readonly property color heroSurface: Qt.tint(raised, Qt.alpha(accent, 0.12))
        readonly property font font: Qt.font({family: plus.theme.font || Qt.application.font.family, pixelSize: 13})
        readonly property int spacing: window.width >= 840 ? 16 : 12
        readonly property int inset: window.width >= 840 ? 24 : 15
        readonly property int radius: 18
        readonly property int transitionMs: 145
    }
    palette.window: design.background
    palette.base: design.sidebar
    palette.button: design.surface
    palette.windowText: design.foreground
    palette.text: design.foreground
    palette.placeholderText: design.muted
    palette.mid: design.line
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
    property var localPlayer: ({})
    property bool phoneMedia: false
    property string localPlayerId: ""
    property var activeTransfers: []
    property string transferFilter: "All"
    property string receiveDirectory: ""
    property var threads: []
    property var threadMessages: []
    property string selectedThread: ""
    property string threadLabel: ""
    property string draftText: ""
    property bool permissionsRefreshing: false
    property string feedback: ""
    property bool failed: false
    property var openFiles: initialFiles
    readonly property var devices: plus.snapshot.devices || []
    readonly property bool managed: plus.snapshot.managed === true
    readonly property bool ready: !!device && device.isPaired && device.isReachable && managed

    function enabled(plugin) {
        return ready && (device.loaded || []).includes("kdeconnect_" + plugin)
    }
    function supported(plugin) {
        return !!device && device.isPaired && (device.supportedPlugins || []).includes("kdeconnect_" + plugin)
    }
    function permitted(key) {
        return permissions.some(entry => entry.key === key && entry.enabled)
    }
    function gateText(key, label) {
        if (!device || !device.isPaired) return "Pair a phone to use " + label + "."
        if (!device.isReachable) return "Reconnect " + device.name + " to continue."
        if (permitted(key)) return "Check the permission on your phone and then refresh this page."
        return "Choose Enable to allow " + label + " for " + device.name + "."
    }
    function gateButton(key, plugin) {
        if (!device || !device.isPaired) return "Pair device"
        if (!device.isReachable || !supported(plugin)) return ""
        return permitted(key) ? "Refresh" : "Enable"
    }
    function useCapability(key) {
        if (!device || !device.isPaired) { showView("Discover"); plus.action("discover", "") }
        else if (permitted(key)) loadView(true)
        else action("permissions", [key, "on"])
    }
    function refreshLocal() { plus.action("desktop-media", "", ["state", localPlayerId]) }
    function fetchThreads() {
        action("sms")
        action("sms-fetch")
    }
    function chooseThread(thread) {
        if (selectedThread !== thread.thread) {
            selectedThread = thread.thread
            threadLabel = (thread.participants || []).join(", ")
            threadMessages = []
            draftText = ""
        }
        action("sms-thread", [selectedThread])
        action("sms-fetch", [selectedThread])
    }
    function clock(ms) {
        return Number(ms) > 0 ? Qt.formatDateTime(new Date(Number(ms)), "MMM d · h:mm AP") : ""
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
            permissionsRefreshing = false
            messages = []
            player = ({})
            activeTransfers = []
            receiveDirectory = ""
            threads = []
            threadMessages = []
            selectedThread = ""
            draftText = ""
        }
        selectedId = id
        device = devices.find(entry => entry.id === id) || null
        if (view === "Discover") view = "Overview"
        loadView()
    }
    function showView(page) {
        if (view !== page) {
            const flickable = content.contentItem
            if (flickable) flickable.contentY = flickable.originY
        }
        view = page
        if (page === "Mirror") plus.mirror.refresh()
        loadView()
    }
    function loadView(refresh) {
        if (device?.isPaired && managed && view !== "Overview" && view !== "Discover" && !permissionsRefreshing) {
            permissionsRefreshing = true
            plus.action("permissions", selectedId)
        }
        if ((view === "Overview" || view === "Transfers") && enabled("share")) plus.action("active-transfers", selectedId)
        if (view === "Transfers" && enabled("share")) plus.action("destination", selectedId)
        if (view === "Media") {
            if (phoneMedia && enabled("mprisremote")) {
                if (refresh) action("media", ["refresh"])
                action("media")
            } else if (!phoneMedia) refreshLocal()
        }
        if (view === "Notifications" && enabled("notifications")) action("notifications")
        if (view === "Messages" && enabled("sms")) {
            if (refresh || threads.length === 0) fetchThreads()
            else action("sms")
        }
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
    Connections {
        target: plus
        function onDevicesChanged() {
            const wasReady = window.ready
            const wasLoaded = (window.device?.loaded || []).join(",")
            window.updateSelection()
            if (!window.enabled("notifications")) window.messages = []
            if (!window.enabled("mprisremote")) window.player = ({})
            if (!window.enabled("sms")) { window.threads = []; window.selectedThread = ""; window.threadMessages = [] }
            if (!window.enabled("share")) {
                window.activeTransfers = []
                window.receiveDirectory = ""
            }
            if (window.ready !== wasReady || (window.device?.loaded || []).join(",") !== wasLoaded) window.loadView()
        }
        function onNotificationsChanged() {
            if (window.view === "Notifications" && window.enabled("notifications")) plus.action("notifications", window.selectedId)
        }
        function onMediaChanged() {
            if (window.view === "Media" && window.phoneMedia && window.enabled("mprisremote")) plus.action("media", window.selectedId)
        }
        function onDesktopMediaChanged() { if (window.view === "Media" && !window.phoneMedia) window.refreshLocal() }
        function onActiveTransfersChanged() {
            if ((window.view === "Transfers" || window.view === "Overview") && window.enabled("share")) plus.action("active-transfers", window.selectedId)
        }
        function onSmsChanged() {
            if (window.view === "Messages" && window.enabled("sms")) {
                plus.action("sms", window.selectedId)
                if (window.selectedThread) plus.action("sms-thread", window.selectedId, [window.selectedThread])
            }
        }
        function onActivity(verb, id, payload, error) {
            if (id.length && id !== window.selectedId) return
            if (verb === "permissions") window.permissionsRefreshing = false
            window.failed = error.length > 0
            if (window.failed) {
                window.feedback = error
                return
            }
            if (verb === "permissions") {
                if (Array.isArray(payload)) window.permissions = payload
                else window.loadView(true)
            } else if (verb === "notifications") {
                window.messages = payload || []
            } else if (verb === "desktop-media" && payload) {
                window.localPlayer = payload
                window.localPlayerId = payload.player || ""
            } else if (verb === "media" && payload) {
                window.player = payload
            } else if (verb === "active-transfers") {
                window.activeTransfers = payload || []
            } else if (verb === "sms") {
                window.threads = (payload || []).slice().sort((left, right) => right.date - left.date)
            } else if (verb === "sms-thread") {
                window.threadMessages = (payload || []).filter(item => item.thread === window.selectedThread)
            } else if (verb === "sms-send") {
                window.draftText = ""
                window.feedback = "SMS submitted to your phone."
            } else if (verb === "cancel-transfer") {
                window.action("active-transfers")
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
                if (typeof payload === "string") window.receiveDirectory = payload
                else {
                    window.feedback = "Download folder saved."
                    if (window.view === "Transfers") plus.action("destination", window.selectedId)
                }
            }
        }
    }

    component StatusBadge: Rectangle {
        id: badge
        required property string label
        required property string glyph
        property bool emphasized: false
        implicitWidth: badgeContents.implicitWidth + 16
        implicitHeight: badgeContents.implicitHeight + 12
        width: implicitWidth
        height: implicitHeight
        radius: height / 2
        color: emphasized ? design.selectedSurface : design.actionSurface
        border.width: 1
        border.color: design.hairline

        Row {
            id: badgeContents
            anchors.centerIn: parent
            spacing: 5
            DmonIcon {
                width: 14; height: 14
                anchors.verticalCenter: parent.verticalCenter
                ink: badge.emphasized ? design.accent : design.muted
                glyph: badge.glyph
            }
            Label {
                text: badge.label
                anchors.verticalCenter: parent.verticalCenter
                color: badge.emphasized ? design.foreground : design.muted
                font.pixelSize: 11
            }
        }
    }

    header: Rectangle {
        color: design.background
        height: 66
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: design.inset
            anchors.rightMargin: design.inset
            spacing: 11
            Image { source: "qrc:/branding/dmon-plus.svg"; Layout.preferredWidth: 33; Layout.preferredHeight: 33 }
            ColumnLayout {
                spacing: 1
                Label { text: "Dmon Plus"; font.pixelSize: 19; font.weight: Font.DemiBold; color: design.foreground }
                Label { text: "Beyond your desktop."; color: design.muted; font.pixelSize: 11 }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                DragHandler { target: null; onActiveChanged: if (active) window.startSystemMove() }
                TapHandler { onDoubleTapped: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized() }
            }
            RowLayout {
                spacing: 2
                DmonButton { design: window.designTokens; text: "Minimize"; glyph: "minimize"; variant: "icon"; onClicked: window.showMinimized() }
                DmonButton { design: window.designTokens; text: window.visibility === Window.Maximized ? "Restore" : "Maximize"; glyph: "maximize"; variant: "icon"; onClicked: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized() }
                DmonButton { design: window.designTokens; text: "Close"; glyph: "close"; variant: "icon"; onClicked: window.close() }
            }
        }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: design.hairline }
    }

    footer: RowLayout {
        height: 34
        DmonIcon { glyph: "lock"; ink: design.muted; Layout.leftMargin: design.inset; Layout.preferredWidth: 13; Layout.preferredHeight: 13 }
        Label { text: "Local connections"; color: design.muted; font.pixelSize: 11 }
        Item { Layout.fillWidth: true }
        Label { Layout.rightMargin: design.inset; text: plus.snapshot.name || ""; color: design.muted; font.pixelSize: 11; textFormat: Text.PlainText }
    }

    RowLayout {
        anchors.fill: parent
        anchors.topMargin: design.inset
        anchors.leftMargin: design.inset
        anchors.rightMargin: design.inset
        spacing: design.spacing
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: window.width >= 840 ? 210 : 170
            radius: design.radius
            color: design.sidebar
            border.width: 1
            border.color: design.hairline
            ScrollView {
                id: sidebar
                anchors.fill: parent
                anchors.margins: 10
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: sidebar.availableWidth
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 5
                        Label { text: "Devices"; Layout.fillWidth: true; color: design.foreground; font.pixelSize: 13; font.weight: Font.DemiBold }
                        DmonButton {
                            design: window.designTokens; variant: "icon"; glyph: "plus"; text: "Pair device"
                            visible: window.devices.length > 0
                            selected: window.view === "Discover"
                            onClicked: { window.showView("Discover"); plus.action("discover", "") }
                        }
                    }
                    Repeater {
                        model: window.devices
                        delegate: DmonButton {
                            required property var modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            variant: "device"
                            selected: window.selectedId === modelData.id && window.view !== "Discover"
                            alignLeft: true
                            glyph: ["phone", "tablet"].includes(modelData.type) ? "phone" : "desktop"
                            text: modelData.name
                            detail: window.statusOf(modelData)
                            onClicked: window.selectDevice(modelData.id)
                        }
                    }
                    DmonButton {
                        visible: window.devices.length === 0
                        design: window.designTokens; Layout.fillWidth: true; alignLeft: true; variant: "outline"; glyph: "plus"
                        text: "Pair device"; selected: window.view === "Discover"
                        onClicked: { window.showView("Discover"); plus.action("discover", "") }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        Layout.bottomMargin: 11
                        Layout.leftMargin: 5
                        Layout.rightMargin: 5
                        implicitHeight: 1
                        color: design.hairline
                    }
                    Repeater {
                        model: [{label:"Overview", glyph:"overview"}, {label:"Transfers", glyph:"transfer"},
                            {label:"Messages", glyph:"message"}, {label:"Notifications", glyph:"bell"},
                            {label:"Media", glyph:"media"}, {label:"Mirror", glyph:"mirror"}, {label:"Settings", glyph:"settings"}]
                        delegate: DmonButton {
                            required property var modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            alignLeft: true
                            variant: "nav"
                            selected: window.view === modelData.label
                            glyph: modelData.glyph
                            text: modelData.label
                            onClicked: window.showView(modelData.label)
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
            clip: true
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
                    id: deviceSummary
                    visible: window.view === "Overview"
                    Layout.fillWidth: true
                    implicitHeight: Math.max(deviceArt.implicitHeight + heroInset * 2, summary.implicitHeight + heroInset * 2)
                    readonly property int heroInset: width >= 560 ? 25 : 17
                    radius: design.radius + 2
                    border.width: 1
                    border.color: design.hairline
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: design.surface }
                        GradientStop { position: 0.62; color: design.surface }
                        GradientStop { position: 1; color: design.heroSurface }
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: deviceSummary.heroInset
                        spacing: 11
                        ColumnLayout {
                            id: summary
                            Layout.fillWidth: true
                            spacing: 7
                            Label {
                                Layout.fillWidth: true
                                text: window.device?.name || "Connect your phone"
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.weight: Font.DemiBold
                                font.pixelSize: deviceSummary.width >= 560 ? 34 : 25
                            }
                            Label {
                                Layout.fillWidth: true
                                visible: !window.device?.isPaired
                                text: window.device ? window.statusOf(window.device)
                                    : "Open Dmon Plus on your phone and join the same network."
                                wrapMode: Text.Wrap
                                color: design.muted
                            }
                            Flow {
                                Layout.fillWidth: true
                                visible: window.device?.isPaired === true
                                spacing: 6
                                StatusBadge {
                                    glyph: window.device?.isReachable ? "checkCircle" : "phone"
                                    label: window.device?.isReachable ? "Connected" : "Offline"
                                    emphasized: window.device?.isReachable === true
                                }
                                StatusBadge {
                                    visible: window.device?.battery !== undefined
                                    glyph: "battery"
                                    label: visible ? window.device.battery + "%" + (window.device.charging ? " · Charging" : "") : ""
                                }
                                StatusBadge {
                                    visible: !!window.device?.isReachable && (window.device.activeProviderNames || []).includes("LAN")
                                    glyph: "network"
                                    label: "Local network"
                                }
                            }
                            DmonButton {
                                design: window.designTokens
                                visible: window.device?.isPaired === true
                                Layout.topMargin: 5
                                text: "Device permissions"
                                glyph: "lock"
                                variant: "outline"
                                onClicked: window.showView("Settings")
                            }
                            Label {
                                visible: !!window.device && !!window.device.verificationKey && (window.device.isPairRequested || window.device.isPairRequestedByPeer)
                                text: visible ? "Compare on both devices   " + window.device.verificationKey : ""
                                color: design.accent
                                font.bold: true
                            }
                            RowLayout {
                                visible: !window.device || !window.device.isPaired
                                DmonButton {
                                    design: window.designTokens; prominent: true
                                    visible: !window.device || window.device?.isPairRequested !== true || window.device?.isPairRequestedByPeer === true
                                    enabled: !window.device || (window.managed && window.device.isReachable && (!window.device.isPairRequestedByPeer || !!window.device.verificationKey))
                                    text: !window.device ? "Discover devices" : window.device.isPairRequestedByPeer ? "Codes match · Accept" : "Request pairing"
                                    onClicked: {
                                        if (!window.device) { window.showView("Discover"); plus.action("discover", "") }
                                        else if (window.device.isPairRequestedByPeer) window.action("accept", [window.device.verificationKey])
                                        else window.action("pair")
                                    }
                                }
                                DmonButton { design: window.designTokens; visible: window.device?.isPairRequested || window.device?.isPairRequestedByPeer || false; text: "Cancel"; onClicked: window.action("reject") }
                            }
                        }
                        DeviceArtwork {
                            id: deviceArt
                            design: window.designTokens
                            Layout.preferredWidth: deviceSummary.width >= 560 ? 188 : 105
                            desktopDevice: !!window.device && !["phone", "tablet"].includes(window.device.type)
                            connected: window.device?.isReachable === true && window.device?.isPaired === true
                        }
                    }
                }

                Label {
                    visible: window.view === "Overview" && window.device?.isPaired === true
                    text: "Quick actions"
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    Layout.topMargin: 3
                }
                GridLayout {
                    visible: window.view === "Overview" && window.device?.isPaired === true
                    Layout.fillWidth: true
                    columns: width >= 560 ? 3 : 2
                    rowSpacing: 9
                    columnSpacing: 9
                    Repeater {
                        model: [
                            {name:"Send files", glyph:"send", plugin:"share", verb:"files"},
                            {name:"Clipboard", glyph:"clipboard", plugin:"clipboard", verb:"clipboard"},
                            {name:"Find phone", glyph:"ring", plugin:"findmyphone", verb:"ring"},
                            {name:"Notifications", glyph:"bell", plugin:"", verb:"Notifications"},
                            {name:"Receive files", glyph:"receive", plugin:"", verb:"receive"},
                            {name:"Media control", glyph:"media", plugin:"", verb:"Media"},
                            {name:"Messages", glyph:"message", plugin:"", verb:"Messages"},
                            {name:"Browse files", glyph:"folder", plugin:"sftp", verb:"browse"},
                            {name:"Mirror phone", glyph:"mirror", plugin:"", verb:"Mirror"}
                        ]
                        delegate: DmonButton {
                            required property var modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            variant: "tile"
                            enabled: !modelData.plugin || (window.ready && window.supported(modelData.plugin))
                            needsPermission: enabled && !!modelData.plugin && !window.enabled(modelData.plugin)
                            detail: needsPermission ? "Enable in Settings" : ""
                            glyph: modelData.glyph
                            text: modelData.name
                            onClicked: {
                                if (needsPermission) {
                                    window.showView("Settings")
                                    return
                                }
                                switch (modelData.verb) {
                                case "files": files.open(); break
                                case "clipboard": plus.sendClipboard(window.selectedId); break
                                case "receive": window.transferFilter = "Received"; window.showView("Transfers"); break
                                case "Notifications": case "Media": case "Messages": case "Mirror": window.showView(modelData.verb); break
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
                ColumnLayout {
                    visible: window.view === "Transfers"
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Transfers"; font.pixelSize: 28; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        DmonButton { design: window.designTokens; text: "Send link"; glyph: "link"; enabled: window.enabled("share"); onClicked: link.open() }
                        DmonButton { design: window.designTokens; text: "Send files"; glyph: "send"; prominent: true; enabled: window.enabled("share"); onClicked: files.open() }
                    }
                    FeatureGate {
                        visible: !window.enabled("share")
                        design: window.designTokens; glyph: "receive"; heading: "Receive from your phone"
                        description: window.ready && window.supported("share") && !window.permitted("files")
                            ? "Allow this paired phone to send files to this computer."
                            : window.gateText("files", "file sharing")
                        buttonText: window.ready && window.supported("share") && !window.permitted("files")
                            ? "Enable file sharing" : window.gateButton("files", "share")
                        onActivated: window.useCapability("files")
                    }
                    Rectangle {
                        visible: window.enabled("share")
                        Layout.fillWidth: true
                        implicitHeight: receiveCard.implicitHeight + 32
                        color: design.surface
                        radius: design.radius
                        border.width: 1
                        border.color: design.hairline
                        ColumnLayout {
                            id: receiveCard
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 16
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "Receive from your phone"; Layout.fillWidth: true; font.pixelSize: 17; font.weight: Font.DemiBold }
                                StatusBadge { label: "Sharing on"; glyph: "checkCircle"; emphasized: true }
                            }
                            Label {
                                Layout.fillWidth: true
                                text: "On your phone, choose Send files or share a file to Dmon Plus."
                                wrapMode: Text.Wrap
                                color: design.muted
                            }
                            Label {
                                visible: window.receiveDirectory !== ""
                                Layout.fillWidth: true
                                text: window.receiveDirectory
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                            }
                            RowLayout {
                                DmonButton { design: window.designTokens; text: "Open folder"; glyph: "folder"; variant: "outline"; onClicked: window.action("open-destination") }
                                DmonButton { design: window.designTokens; text: "Change folder"; variant: "quiet"; onClicked: folder.open() }
                            }
                        }
                    }
                    RowLayout {
                        Repeater {
                            model: ["All", "Received", "Sent"]
                            delegate: DmonButton {
                                required property string modelData
                                design: window.designTokens; variant: "outline"; text: modelData
                                selected: window.transferFilter === modelData
                                onClicked: window.transferFilter = modelData
                            }
                        }
                    }
                }
                Rectangle {
                    id: historyCard
                    visible: window.view === "Transfers" || (window.view === "Overview" && window.device?.isPaired === true)
                    Layout.fillWidth: true
                    implicitHeight: Math.max(122, history.implicitHeight + 24)
                    color: dropArea.containsDrag ? design.raised : design.surface
                    radius: design.radius
                    border.width: 1
                    border.color: dropArea.containsDrag ? design.accent : design.hairline
                    readonly property var deviceHistory: plus.transfers.filter(entry => entry.deviceId === window.selectedId)
                    readonly property var records: window.view === "Transfers"
                        ? deviceHistory.filter(entry => window.transferFilter === "All" || entry.direction === window.transferFilter.toLowerCase())
                        : deviceHistory.slice(0, 2)
                    readonly property var currentJobs: window.view === "Transfers"
                        ? window.activeTransfers.filter(entry => window.transferFilter === "All" || entry.direction === window.transferFilter.toLowerCase())
                        : window.activeTransfers.slice(0, 2)
                    DropArea {
                        id: dropArea
                        anchors.fill: parent
                        enabled: window.enabled("share")
                        onDropped: drop => { if (drop.hasUrls) { plus.sendFiles(window.selectedId, drop.urls); drop.acceptProposedAction() } }
                    }
                    ColumnLayout {
                        id: history
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            DmonIcon { glyph: "transfer"; ink: design.accent; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
                            Label { text: window.view === "Transfers" ? "Transfer activity" : "Recent transfers"; font.pixelSize: 15; font.bold: true }
                            Item { Layout.fillWidth: true }
                            DmonButton { design: window.designTokens; visible: window.view !== "Transfers"; variant: "quiet"; text: "View all"; onClicked: window.showView("Transfers") }
                        }
                        Label {
                            visible: historyCard.records.length === 0 && historyCard.currentJobs.length === 0
                            text: dropArea.containsDrag ? "Drop to send these files"
                                : window.view === "Transfers" && window.transferFilter === "Received" ? "No files received from this device yet."
                                : window.enabled("share") ? "Drop files here to send them to your phone." : "No transfers yet"
                            color: design.muted
                            Layout.topMargin: 10
                        }
                        Repeater {
                            model: historyCard.currentJobs
                            delegate: TransferRow {
                                required property var modelData
                                design: window.designTokens; transfer: modelData
                                onCancel: window.action("cancel-transfer", [modelData.id])
                            }
                        }
                        Repeater {
                            model: historyCard.records
                            delegate: TransferRow {
                                required property var modelData
                                design: window.designTokens; transfer: modelData; detailed: window.view === "Transfers"
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: window.view === "Discover"
                    Layout.fillWidth: true
                    Label { text: "Discover devices"; font.pixelSize: 28; font.weight: Font.DemiBold }
                    Label { Layout.fillWidth: true; text: "Choose a device in the sidebar or add an address on your network."; color: design.muted; wrapMode: Text.Wrap }
                    RowLayout {
                        DmonField { id: address; design: window.designTokens; Layout.fillWidth: true; placeholderText: "Device IP address"; onAccepted: plus.action("address", "", [text.trim()]) }
                        DmonButton { design: window.designTokens; text: "Add address"; enabled: address.text.trim().length > 0; onClicked: plus.action("address", "", [address.text.trim()]) }
                        DmonButton { design: window.designTokens; text: "Refresh"; onClicked: plus.action("discover", "") }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Messages"
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Messages"; font.pixelSize: 28; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        DmonButton { design: window.designTokens; enabled: window.enabled("sms"); text: "Refresh"; glyph: "transfer"; onClicked: window.fetchThreads() }
                        DmonButton { design: window.designTokens; prominent: true; enabled: window.enabled("sms"); text: "New SMS"; glyph: "plus"; onClicked: newSms.open() }
                    }
                    FeatureGate {
                        visible: !window.enabled("sms")
                        design: window.designTokens; glyph: "message"; heading: "SMS on your phone"
                        description: window.gateText("messages", "SMS access")
                        buttonText: window.gateButton("messages", "sms")
                        onActivated: window.useCapability("messages")
                    }
                    RowLayout {
                        visible: window.enabled("sms")
                        Layout.fillWidth: true
                        spacing: 9
                        Rectangle {
                            id: conversationsPanel
                            Layout.fillWidth: !window.selectedThread
                            Layout.preferredWidth: window.selectedThread ? Math.min(218, content.availableWidth * .40) : 300
                            Layout.alignment: Qt.AlignTop
                            implicitHeight: conversationList.implicitHeight + 20
                            radius: design.radius; color: design.surface
                            ColumnLayout {
                                id: conversationList
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                                spacing: 5
                                Label { text: "Conversations"; font.bold: true }
                                Label { Layout.fillWidth: true; visible: window.threads.length === 0; text: "No SMS conversations received yet. Check SMS access on your phone."; wrapMode: Text.Wrap; color: design.muted }
                                DmonField { id: threadSearch; design: window.designTokens; visible: window.threads.length > 3; Layout.fillWidth: true; placeholderText: "Find a conversation" }
                                Repeater {
                                    model: window.threads.filter(entry => (entry.participants || []).join(" ").includes(threadSearch.text.trim()))
                                    delegate: DmonButton {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: 44
                                        design: window.designTokens; glyph: "message"; alignLeft: true; variant: "device"
                                        selected: window.selectedThread === modelData.thread
                                        text: (modelData.participants || []).join(", ") || "SMS conversation"
                                        detail: appearance.hideNotificationContent ? window.clock(modelData.date) : modelData.body || window.clock(modelData.date)
                                        onClicked: window.chooseThread(modelData)
                                    }
                                }
                            }
                        }
                        Rectangle {
                            visible: window.selectedThread !== ""
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            implicitHeight: threadContent.implicitHeight + 22
                            radius: design.radius; color: design.surface
                            ColumnLayout {
                                id: threadContent
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 11
                                spacing: 8
                                Label { Layout.fillWidth: true; text: window.threadLabel; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; font.bold: true }
                                Label { visible: window.threadMessages.length === 0; Layout.fillWidth: true; color: design.muted; wrapMode: Text.Wrap; text: "Waiting for messages from the phone." }
                                Repeater {
                                    model: window.threadMessages.slice(-35)
                                    delegate: ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Rectangle {
                                            Layout.maximumWidth: threadContent.width * .90
                                            Layout.preferredWidth: Math.min(threadContent.width * .90, body.implicitWidth + 18)
                                            Layout.alignment: modelData.incoming ? Qt.AlignLeft : Qt.AlignRight
                                            implicitHeight: body.implicitHeight + 13
                                            color: modelData.incoming ? design.raised : Qt.tint(design.raised, Qt.alpha(design.accent, .14))
                                            radius: 9
                                            Label { id: body; anchors.fill: parent; anchors.margins: 7; text: modelData.body || (modelData.attachment ? "Attachment" : ""); textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere }
                                        }
                                        Label { Layout.alignment: modelData.incoming ? Qt.AlignLeft : Qt.AlignRight; text: window.clock(modelData.date); color: design.muted; font.pixelSize: 10 }
                                    }
                                }
                                DmonField { id: smsReply; design: window.designTokens; Layout.fillWidth: true; placeholderText: "Write an SMS"; maximumLength: 4000; text: window.draftText; onTextEdited: window.draftText = text }
                                DmonButton {
                                    design: window.designTokens; prominent: true; text: "Send SMS"; glyph: "send"; Layout.alignment: Qt.AlignRight
                                    enabled: window.draftText.trim().length > 0 && window.threadMessages.length > 0
                                    onClicked: window.action("sms-send", [window.selectedThread, "", window.draftText])
                                }
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Notifications"
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Notifications"; font.pixelSize: 28; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        DmonButton { design: window.designTokens; text: "Refresh"; glyph: "transfer"; enabled: window.enabled("notifications"); onClicked: window.action("notifications") }
                    }
                    FeatureGate {
                        visible: !window.enabled("notifications")
                        design: window.designTokens; glyph: "bell"; heading: "Phone notifications"
                        description: window.gateText("notifications", "notification sharing")
                        buttonText: window.gateButton("notifications", "notifications")
                        onActivated: window.useCapability("notifications")
                    }
                    CheckBox { visible: window.enabled("notifications"); checked: appearance.hideNotificationContent; text: "Hide notification contents"; onToggled: appearance.hideNotificationContent = checked }
                    FeatureGate {
                        visible: window.enabled("notifications") && window.messages.length === 0
                        design: window.designTokens; glyph: "bell"; heading: "No active notifications"
                        description: "Enable notification sharing and notification access in Dmon Plus on your phone."
                    }
                    Repeater {
                        model: window.view === "Notifications" ? window.messages.slice().sort((left, right) => (right.time || 0) - (left.time || 0)) : []
                        delegate: Rectangle {
                            id: notificationCard
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: notificationRow.implicitHeight + 22; radius: design.radius; color: design.surface
                            RowLayout {
                                id: notificationRow
                                anchors.fill: parent; anchors.margins: 11
                                Image {
                                    visible: notificationCard.modelData.hasIcon === true && status !== Image.Error
                                    source: notificationCard.modelData.iconPath ? "file://" + notificationCard.modelData.iconPath : ""
                                    Layout.preferredWidth: 27; Layout.preferredHeight: 27; fillMode: Image.PreserveAspectFit
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { Layout.fillWidth: true; text: notificationCard.modelData.appName || "Phone notification"; textFormat: Text.PlainText; elide: Text.ElideRight; font.bold: true }
                                    Label { visible: !appearance.hideNotificationContent && text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: notificationCard.modelData.title || "" }
                                    Label { visible: !appearance.hideNotificationContent && text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: notificationCard.modelData.text || notificationCard.modelData.ticker || ""; color: design.muted }
                                    Label { visible: text !== ""; text: window.clock(notificationCard.modelData.time); color: design.muted; font.pixelSize: 10 }
                                }
                                DmonButton { design: window.designTokens; visible: !!notificationCard.modelData.replyId; text: "Reply"; glyph: "message"; onClicked: { response.notificationId = notificationCard.modelData.id; response.open() } }
                                DmonButton { design: window.designTokens; visible: notificationCard.modelData.dismissable === true; text: "Dismiss"; onClicked: window.action("dismiss", [notificationCard.modelData.id]) }
                            }
                        }
                    }
                }
                ColumnLayout {
                    id: mediaPage
                    readonly property var state: window.phoneMedia ? window.player : window.localPlayer
                    visible: window.view === "Media"
                    Layout.fillWidth: true
                    Label { text: "Media"; font.pixelSize: 28; font.weight: Font.DemiBold }
                    RowLayout {
                        DmonButton { design: window.designTokens; variant: "outline"; glyph: "desktop"; text: "This desktop"; selected: !window.phoneMedia; onClicked: { window.phoneMedia = false; window.refreshLocal() } }
                        DmonButton { design: window.designTokens; variant: "outline"; glyph: "phone"; text: "Phone"; selected: window.phoneMedia; onClicked: { window.phoneMedia = true; window.loadView(true) } }
                        Item { Layout.fillWidth: true }
                        DmonButton { design: window.designTokens; text: "Refresh players"; glyph: "transfer"; enabled: !window.phoneMedia || window.enabled("mprisremote"); onClicked: window.loadView(true) }
                    }
                    FeatureGate {
                        visible: window.phoneMedia && !window.enabled("mprisremote")
                        design: window.designTokens; glyph: "media"; heading: "Control phone playback"
                        description: window.gateText("phone-media", "phone media control")
                        buttonText: window.gateButton("phone-media", "mprisremote")
                        onActivated: window.useCapability("phone-media")
                    }
                    FeatureGate {
                        visible: window.phoneMedia ? window.enabled("mprisremote") && !(window.player.playerList || []).length : !(window.localPlayer.players || []).length
                        design: window.designTokens; glyph: "media"; heading: "No media players found"
                        description: window.phoneMedia ? "Start playback on the phone and allow media access in the companion app." : "Start playback in a desktop app that exposes MPRIS controls."
                    }
                    ComboBox {
                        visible: model.length > 0
                        Layout.fillWidth: true
                        model: window.phoneMedia ? (window.player.playerList || []) : (window.localPlayer.players || []).map(entry => entry.name)
                        currentIndex: window.phoneMedia ? (window.player.playerList || []).indexOf(window.player.player || "") : (window.localPlayer.players || []).findIndex(entry => entry.id === window.localPlayerId)
                        onActivated: {
                            if (window.phoneMedia) window.action("media", ["player", currentText])
                            else { window.localPlayerId = window.localPlayer.players[currentIndex].id; window.refreshLocal() }
                        }
                    }
                    Rectangle {
                        visible: !!mediaPage.state.player
                        Layout.fillWidth: true
                        implicitHeight: mediaCard.implicitHeight + 24
                        radius: design.radius; color: design.surface
                        ColumnLayout {
                            id: mediaCard
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                            spacing: 11
                            RowLayout {
                                Layout.fillWidth: true
                                Rectangle {
                                    Layout.preferredWidth: 64; Layout.preferredHeight: 64; radius: 10; color: design.raised; clip: true
                                    Image { id: coverArt; anchors.fill: parent; source: mediaPage.state.art || ""; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    DmonIcon { visible: coverArt.status !== Image.Ready; anchors.centerIn: parent; width: 25; height: 25; ink: design.accent; glyph: "media" }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { Layout.fillWidth: true; text: mediaPage.state.title || "No track information"; textFormat: Text.PlainText; wrapMode: Text.Wrap; font.pixelSize: 17; font.bold: true }
                                    Label { Layout.fillWidth: true; visible: text !== ""; text: [mediaPage.state.artist, mediaPage.state.album].filter(value => !!value).join(" · "); textFormat: Text.PlainText; wrapMode: Text.Wrap; color: design.muted }
                                    Label { text: mediaPage.state.isPlaying ? "Playing" : "Idle or paused"; color: design.accent; font.pixelSize: 11 }
                                }
                            }
                            RowLayout {
                                DmonButton { design: window.designTokens; text: "Previous"; enabled: window.phoneMedia || !!mediaPage.state.canPrevious; onClicked: mediaPage.command("Previous") }
                                DmonButton { design: window.designTokens; prominent: true; text: mediaPage.state.isPlaying ? "Pause" : "Play"; enabled: window.phoneMedia || (mediaPage.state.isPlaying ? !!mediaPage.state.canPause : !!mediaPage.state.canPlay); onClicked: mediaPage.command(text) }
                                DmonButton { design: window.designTokens; text: "Next"; enabled: window.phoneMedia || !!mediaPage.state.canNext; onClicked: mediaPage.command("Next") }
                            }
                            Slider {
                                visible: mediaPage.state.canSeek === true && (mediaPage.state.length || 0) > 0
                                Layout.fillWidth: true; from: 0; to: mediaPage.state.length || 1; value: mediaPage.state.position || 0
                                Accessible.name: "Playback position"
                                onPressedChanged: if (!pressed && visible) mediaPage.command("position", Math.round(value).toString())
                            }
                            RowLayout {
                                visible: mediaPage.state.canVolume === true
                                Label { text: "Volume" }
                                Slider {
                                    Layout.fillWidth: true; from: 0; to: 100; value: mediaPage.state.volume || 0
                                    Accessible.name: "Volume"
                                    onPressedChanged: if (!pressed && visible) mediaPage.command("volume", Math.round(value).toString())
                                }
                            }
                        }
                    }
                    DmonButton {
                        design: window.designTokens; visible: window.device?.isPaired === true && window.managed && window.supported("mpriscontrol")
                        text: window.permitted("media-control") ? "Disable phone control of this desktop" : "Let your phone control this desktop"
                        glyph: "desktop"
                        onClicked: window.action("permissions", ["media-control", window.permitted("media-control") ? "off" : "on"])
                    }
                    function command(verb, amount) {
                        if (window.phoneMedia) window.action("media", amount === undefined ? [verb] : [verb, amount])
                        else plus.action("desktop-media", "", [verb, window.localPlayerId, amount === undefined ? "" : amount])
                    }
                }
                ColumnLayout {
                    visible: window.view === "Mirror"
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Phone mirroring"; Layout.fillWidth: true; font.pixelSize: 28; font.weight: Font.DemiBold }
                        DmonButton {
                            design: window.designTokens
                            text: plus.mirror?.running ? "Stop mirror" : "Refresh"
                            glyph: plus.mirror?.running ? "close" : "transfer"
                            enabled: plus.mirror?.refreshing !== true
                            onClicked: if (plus.mirror.running) plus.mirror.stop(); else plus.mirror.refresh()
                        }
                    }
                    FeatureGate {
                        design: window.designTokens
                        glyph: "mirror"
                        heading: "View your Android screen"
                        description: "Use an Android device authorized over USB or paired in Android Wireless debugging. Start mirroring here when you are ready to share your screen."
                        buttonText: plus.mirror?.running || plus.mirror?.refreshing ? "" : "Pair wirelessly"
                        onActivated: wirelessPair.open()
                    }
                    Label {
                        Layout.fillWidth: true
                        text: plus.mirror?.status || ""
                        visible: text !== ""
                        color: design.muted
                        wrapMode: Text.Wrap
                        Accessible.role: Accessible.StatusBar
                    }
                    Repeater {
                        model: window.view === "Mirror" ? plus.mirror?.devices || [] : []
                        delegate: DmonButton {
                            required property var modelData
                            design: window.designTokens
                            Layout.fillWidth: true
                            variant: "tile"
                            glyph: "phone"
                            text: "Mirror " + modelData.name
                            detail: modelData.transport
                            enabled: plus.mirror?.running !== true && plus.mirror?.refreshing !== true
                            onClicked: plus.mirror.start(modelData.serial)
                        }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Settings"
                    Layout.fillWidth: true
                    Label { text: "Settings"; font.pixelSize: 28; font.weight: Font.DemiBold }
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: appearanceSettings.implicitHeight + 28; radius: design.radius; color: design.surface
                        border.width: 1; border.color: design.hairline
                        ColumnLayout {
                            id: appearanceSettings
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                            Label { text: "Appearance"; font.bold: true; font.pixelSize: 15 }
                            CheckBox { text: "Use the design reference palette"; checked: appearance.referencePalette; onToggled: appearance.referencePalette = checked }
                            CheckBox { text: "Hide notification and message previews"; checked: appearance.hideNotificationContent; onToggled: appearance.hideNotificationContent = checked }
                        }
                    }
                    FeatureGate {
                        visible: !window.device?.isPaired
                        design: window.designTokens; glyph: "lock"; heading: "Device permissions"
                        description: "Pair a phone to manage what it can share with this desktop."
                        buttonText: "Pair device"; onActivated: window.showView("Discover")
                    }
                    Rectangle {
                        visible: window.device?.isPaired === true
                        Layout.fillWidth: true; implicitHeight: permissionSettings.implicitHeight + 28; radius: design.radius; color: design.surface
                        border.width: 1; border.color: design.hairline
                        ColumnLayout {
                            id: permissionSettings
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                            Label { Layout.fillWidth: true; text: window.device?.name || "Device permissions"; textFormat: Text.PlainText; elide: Text.ElideRight; font.bold: true; font.pixelSize: 15 }
                            Label { visible: window.permissionsRefreshing; text: "Reading device permissions…"; color: design.muted }
                            Repeater {
                                model: window.view === "Settings" ? window.permissions.filter(entry => entry.available) : []
                                delegate: Switch {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    checked: modelData.enabled
                                    onToggled: window.action("permissions", [modelData.key, checked ? "on" : "off"])
                                }
                            }
                        }
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        DmonButton { design: window.designTokens; visible: window.enabled("share"); glyph: "folder"; text: "Set download folder"; onClicked: folder.open() }
                        DmonButton { design: window.designTokens; visible: window.device?.isReachable === true; glyph: "lock"; text: "Certificate fingerprints"; onClicked: window.action("fingerprint") }
                        DmonButton { design: window.designTokens; visible: window.device?.isReachable === true && window.device?.isPaired === true; glyph: "ring"; text: "Send ping"; onClicked: window.action("ping") }
                        DmonButton { design: window.designTokens; visible: window.device?.isPaired === true; glyph: "close"; text: "Unpair device"; onClicked: unpair.open() }
                    }
                }
            }
        }
    }

    FileDialog { id: files; title: "Send files"; fileMode: FileDialog.OpenFiles; onAccepted: plus.sendFiles(window.selectedId, selectedFiles) }
    FolderDialog { id: folder; title: "Choose download folder"; onAccepted: plus.setDestination(window.selectedId, selectedFolder) }
    Dialog {
        id: wirelessPair
        title: "Pair Android for mirroring"
        anchors.centerIn: parent
        modal: true
        standardButtons: Dialog.Cancel
        ColumnLayout {
            width: Math.min(410, window.width - 70)
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "On Android, open Developer options → Wireless debugging → Pair device with pairing code."
            }
            DmonField { id: pairingAddress; design: window.designTokens; Layout.fillWidth: true; placeholderText: "IP address and pairing port" }
            DmonField {
                id: pairingCode
                design: window.designTokens
                Layout.fillWidth: true
                placeholderText: "Six-digit pairing code"
                echoMode: TextInput.Password
                maximumLength: 6
                inputMethodHints: Qt.ImhDigitsOnly
            }
            DmonButton {
                design: window.designTokens
                Layout.alignment: Qt.AlignRight
                text: "Pair Android"
                prominent: true
                enabled: pairingAddress.text.trim().length > 0 && /^[0-9]{6}$/.test(pairingCode.text)
                onClicked: {
                    plus.mirror.pairWireless(pairingAddress.text.trim(), pairingCode.text)
                    wirelessPair.close()
                }
            }
        }
        onOpened: pairingAddress.forceActiveFocus()
        onClosed: { pairingAddress.clear(); pairingCode.clear() }
    }
    Dialog {
        id: link; title: "Send a link"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Ok | Dialog.Cancel
        DmonField { id: url; design: window.designTokens; width: 330; placeholderText: "https://" }
        onOpened: { url.text = ""; url.forceActiveFocus() }
        onAccepted: window.action("link", [url.text.trim()])
    }
    Dialog {
        id: newSms; title: "New SMS"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Cancel
        ColumnLayout {
            width: Math.min(360, window.width - 70)
            DmonField { id: phoneNumber; design: window.designTokens; Layout.fillWidth: true; placeholderText: "Phone number"; maximumLength: 25 }
            DmonField { id: smsBody; design: window.designTokens; Layout.fillWidth: true; placeholderText: "Message"; maximumLength: 4000 }
            DmonButton {
                design: window.designTokens; prominent: true; glyph: "send"; text: "Send SMS"; Layout.alignment: Qt.AlignRight
                enabled: phoneNumber.text.trim().length > 0 && smsBody.text.trim().length > 0 && window.enabled("sms")
                onClicked: { window.action("sms-send", ["", phoneNumber.text.trim(), smsBody.text]); newSms.close() }
            }
        }
        onOpened: { phoneNumber.text = ""; smsBody.text = ""; phoneNumber.forceActiveFocus() }
    }
    Dialog {
        id: response; property string notificationId; title: "Reply"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Ok | Dialog.Cancel
        DmonField { id: replyText; design: window.designTokens; width: 330; placeholderText: "Message" }
        onOpened: { replyText.text = ""; replyText.forceActiveFocus() }
        onAccepted: window.action("reply", [notificationId, replyText.text])
    }
    Dialog { id: details; property string body; title: "Certificate fingerprints"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Close; Label { width: 420; wrapMode: Text.WrapAnywhere; text: details.body; textFormat: Text.PlainText } }
    Dialog { id: unpair; title: "Unpair device?"; anchors.centerIn: parent; modal: true; standardButtons: Dialog.Ok | Dialog.Cancel; Label { text: "Trust will be revoked for this device." } onAccepted: window.action("unpair") }
}
