// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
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
        property bool hideNotificationContent: true
    }
    Core.Settings {
        id: mirrorOptions
        category: "mirror"
        property bool control: true
        property bool sound: false
        property bool screenOff: false
    }
    QtObject {
        id: design
        readonly property var colors: plus.theme.colors || ({})
        readonly property color background: colors.bg0 || systemColors.window
        readonly property color sidebar: colors.bg1 || systemColors.base
        readonly property color surface: colors.surface || systemColors.alternateBase
        readonly property color actionSurface: colors.action || Qt.tint(surface, Qt.alpha(raised, 0.24))
        readonly property color raised: colors.elevated || systemColors.button
        readonly property color line: colors.border || systemColors.mid
        readonly property color foreground: colors.fg || systemColors.windowText
        readonly property color muted: colors.fg2 || systemColors.placeholderText
        readonly property color accent: colors.accent || systemColors.highlight
        readonly property color accentText: colors.on_accent || systemColors.highlightedText
        readonly property color danger: colors.error || systemColors.windowText
        readonly property color hairline: Qt.tint(surface, Qt.alpha(line, 0.58))
        readonly property color iconSurface: Qt.tint(raised, Qt.alpha(accent, 0.065))
        readonly property color selectedSurface: Qt.tint(raised, Qt.alpha(accent, 0.09))
        // Dmon publishes separate text shades because a fill accent can be too pale to read on a light theme.
        readonly property color accentInk: readable(colors.accent_ink || accent)
        readonly property color dangerInk: readable(colors.error_ink || danger)

        function luminance(shade: color): real {
            const part = value => value <= 0.04045 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4)
            return 0.2126 * part(shade.r) + 0.7152 * part(shade.g) + 0.0722 * part(shade.b)
        }
        // Moves a text shade towards the foreground until it reads at 4.5:1 on the most tinted surface.
        function readable(shade: color): color {
            const behind = luminance(Qt.tint(raised, Qt.alpha(accent, 0.14)))
            for (let step = 0; step <= 20; ++step) {
                const ink = Qt.tint(shade, Qt.alpha(foreground, step / 20))
                const front = luminance(ink)
                if ((Math.max(front, behind) + 0.05) / (Math.min(front, behind) + 0.05) >= 4.5) return ink
            }
            return foreground
        }
        readonly property string family: plus.theme.font || ["JetBrainsMono Nerd Font", "JetBrains Mono"]
            .find(name => Qt.fontFamilies().includes(name)) || Qt.application.font.family
        readonly property font font: Qt.font({family: family, pixelSize: 13})
        readonly property int spacing: window.width >= 840 ? 16 : 12
        readonly property int inset: window.width >= 840 ? 28 : 16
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
    palette.highlightedText: design.accentText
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
    // Rows are rebuilt only when this list changes, not each time a value does.
    property var permissionKeys: []
    // What was just chosen, shown until the phone's settings have caught up.
    property var chosenPermissions: ({})
    property string feedback: ""
    property bool failed: false
    property var openFiles: initialFiles
    property string wantedId: initialDevice
    property var seenRequests: []
    readonly property var devices: plus.snapshot.devices || []
    readonly property bool managed: plus.snapshot.managed === true
    readonly property bool sharing: enabled("share")
    readonly property var deviceHistory: plus.transfers.filter(entry => entry.deviceId === selectedId)
    readonly property var timeline: view === "Overview" ? buildTimeline() : []
    readonly property bool ready: !!device && device.isPaired && device.isReachable && managed

    function enabled(plugin) {
        return ready && (device.loaded || []).includes("kdeconnect_" + plugin)
    }
    function supported(plugin) {
        return !!device && device.isPaired && (device.supportedPlugins || []).includes("kdeconnect_" + plugin)
    }
    onPermissionsChanged: {
        const keys = permissions.filter(entry => entry.available).map(entry => entry.key)
        if (keys.join() !== permissionKeys.join()) permissionKeys = keys
    }
    function choosePermission(key, on) {
        chosenPermissions = Object.assign({}, chosenPermissions, {[key]: on})
        choiceTimer.restart()
        action("permissions", [key, on ? "on" : "off"])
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
        if (!device || !device.isPaired) discover()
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
    function showDevice(id) {
        wantedId = ""
        if (selectedId !== id) selectDevice(id)
        showView("Overview")
    }
    function updateSelection() {
        // A phone that asks to pair comes to the front once. After that the choice is the user's again.
        const requests = devices.filter(entry => entry.isPairRequestedByPeer).map(entry => entry.id)
        const fresh = requests.find(id => !seenRequests.includes(id))
        seenRequests = requests
        if (wantedId && devices.some(entry => entry.id === wantedId)) showDevice(wantedId)
        else if (fresh) showDevice(fresh)
        device = devices.find(entry => entry.id === selectedId) || null
        if (!device && devices.length > 0) {
            selectDevice((devices.find(entry => entry.isPaired) || devices[0]).id)
        }
    }
    function selectDevice(id) {
        if (selectedId !== id) {
            permissions = []
            chosenPermissions = ({})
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
        if (page === "Overview" && commandBox.visible) commandBox.focusInput()
    }
    function loadView(refresh) {
        if (device?.isPaired && managed && view !== "Overview" && view !== "Discover" && !permissionsRefreshing) {
            permissionsRefreshing = true
            plus.action("permissions", selectedId)
        }
        if (sharing) plus.action("active-transfers", selectedId)
        if (view === "Transfers" && enabled("share")) plus.action("destination", selectedId)
        if (view === "Media") {
            if (phoneMedia && enabled("mprisremote")) {
                if (refresh) action("media", ["refresh"])
                action("media")
            } else if (!phoneMedia) refreshLocal()
        }
        if (enabled("notifications")) plus.action("notifications", selectedId)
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
    function notify(text) {
        failed = false
        feedback = text
        feedbackTimer.restart()
    }
    function headline() {
        if (!device) return "Connect your phone."
        if (device.isPairRequestedByPeer) return device.name + " wants to pair."
        if (device.isPairRequested) return "Pairing with " + device.name + "."
        if (!device.isPaired) return device.isReachable ? device.name + " is ready to pair." : device.name + " is unavailable."
        return device.name + (device.isReachable ? " is connected." : " is offline.")
    }
    function subline() {
        if (!device) return "Open Dmon Plus on your phone and join the same network."
        if (device.isPairRequestedByPeer || device.isPairRequested) return "Check that both devices show the same code."
        if (!device.isPaired) return device.isReachable ? "Pair it to share files, notifications and media." : "Open Dmon Plus on it and join the same network."
        if (!device.isReachable) return "Open Dmon Plus on it and join the same network."
        const place = (device.activeProviderNames || []).includes("LAN") ? "on your local network" : ""
        if (device.battery === undefined) return place ? "Connected " + place : "Ready to use"
        const power = "<b><font color=\"" + design.foreground + "\">" + device.battery + "%" + (device.charging ? " and charging" : " battery") + "</font></b>"
        return place ? power + ", " + place : power
    }
    function command(key, title, glyph, detail, plugin, extra) {
        let reason = ""
        let needsPermission = false
        if (plugin && !ready) reason = device?.isReachable ? "Unavailable" : "Phone is offline"
        else if (plugin && !supported(plugin)) reason = "Not supported by this phone"
        else if (plugin && !enabled(plugin)) { reason = "Turn on in Settings"; needsPermission = true }
        return Object.assign({key: key, title: title, glyph: glyph, detail: reason || detail,
            available: reason === "", needsPermission: needsPermission}, extra || {})
    }
    function commandList() {
        const list = []
        if (openFiles.length > 0)
            list.push(command("opened", openFiles.length === 1 ? "Send this file" : "Send " + openFiles.length + " files", "send",
                String(openFiles[0]).split("/").pop() + (openFiles.length > 1 ? " and more" : ""), "share", {primary: true}))
        return list.concat([
            command("files", "Send files", "send", "Choose files on this PC", "share", {primary: true, keywords: "share upload"}),
            command("clipboard", "Send clipboard", "clipboard", "Text only", "clipboard", {primary: true, keywords: "copy paste", shortcut: "Ctrl+Shift+V"}),
            command("browse", "Browse phone", "folder", "Folders you have shared", "sftp", {primary: true, keywords: "files folders", shortcut: "Ctrl+B"}),
            command("page", "Mirror phone", "mirror", "See and control it", "", {primary: true, keywords: "screen", shortcut: "Ctrl+M", payload: "Mirror"}),
            command("ring", "Ring phone", "ring", "Help me find it", "findmyphone", {primary: true, keywords: "find lost", shortcut: "Ctrl+R"}),
            command("link", "Send link", "link", "Open a web page on the phone", "share", {keywords: "url web"}),
            command("receive", "Receive files", "receive", "See where files are saved", "", {keywords: "download"}),
            command("page", "Transfers", "transfer", "Open page", "", {payload: "Transfers", keywords: "history"}),
            command("page", "Messages", "message", "Open page", "", {payload: "Messages", keywords: "sms text"}),
            command("page", "Notifications", "bell", "Open page", "", {payload: "Notifications", keywords: "alerts"}),
            command("page", "Media", "media", "Open page", "", {payload: "Media", keywords: "music play pause"}),
            command("page", "Device permissions", "lock", "Open Settings", "", {payload: "Settings", keywords: "settings privacy theme"}),
            command("ping", "Send ping", "ring", "Test the connection", "ping", {keywords: "test"}),
            command("discover", "Add device", "plus", "Pair another phone", "", {keywords: "pair discover"})
        ])
    }
    function runCommand(entry) {
        if (entry.needsPermission) { showView("Settings"); return }
        if (!entry.available) return
        switch (entry.key) {
        case "opened": action("send", openFiles); break
        case "files": files.open(); break
        case "clipboard": plus.sendClipboard(selectedId); break
        case "link": if (entry.payload) action("link", [entry.payload]); else link.open(); break
        case "receive": transferFilter = "Received"; showView("Transfers"); break
        case "discover": discover(); break
        case "page": showView(entry.payload); break
        default: action(entry.key)
        }
    }
    function runShortcut(shortcut) {
        const entry = commandList().find(item => item.shortcut === shortcut)
        if (entry) runCommand(entry)
    }
    function discover() {
        showView("Discover")
        plus.action("discover", "")
    }
    function sendDropped(urls) {
        const list = Array.from(urls)
        const local = list.filter(url => String(url).startsWith("file:"))
        if (local.length > 0) plus.sendFiles(selectedId, local)
        else if (list.length > 0) action("link", [String(list[0])])
    }
    function sizeLabel(size) {
        if (!(size > 0)) return ""
        if (size >= 1048576) return (size / 1048576).toFixed(1) + " MiB"
        if (size >= 1024) return (size / 1024).toFixed(1) + " KiB"
        return size + " B"
    }
    function buildTimeline() {
        const running = activeTransfers.slice(0, 3).map(item => ({
            running: true, when: "Now", glyph: item.direction === "sent" ? "send" : "receive",
            title: (item.direction === "sent" ? "Sending " : "Receiving ") + item.name,
            detail: item.progress === undefined ? "" : Math.round(item.progress * 100) + "%",
            progress: item.progress, button: "Cancel batch", key: "cancel", payload: item.id}))
        const past = []
        const apps = {}
        for (const item of messages) {
            const name = item.appName || "Phone"
            const group = apps[name] || (apps[name] = {count: 0, time: 0, title: ""})
            group.count++
            if (group.count === 1 || Number(item.time) > group.time) {
                group.time = Number(item.time) || 0
                group.title = item.title || ""
            }
        }
        for (const name in apps) {
            const group = apps[name]
            past.push({time: group.time || Date.now(), known: group.time > 0, glyph: "bell", title: name,
                detail: !appearance.hideNotificationContent && group.count === 1 && group.title ? group.title
                    : group.count + (group.count === 1 ? " new notification" : " new notifications"),
                button: "Show", key: "notifications"})
        }
        for (const item of deviceHistory) {
            const sent = item.direction === "sent"
            const size = sizeLabel(item.bytes)
            const failure = item.state !== "done"
            const word = !failure ? (sent ? "sent" : "saved") : item.state === "cancelled" ? "cancelled"
                : ({destination: "could not be saved", filename: "name rejected"})[item.reason] || "interrupted"
            past.push({time: Date.parse(item.at) || 0, known: !!item.at, failed: item.state === "error",
                glyph: failure ? "close" : sent ? "send" : "receive", title: item.name || "File",
                detail: word + (!failure && size ? ", " + size : ""),
                button: sent ? (failure && sharing ? "Choose again" : "") : failure || !item.id ? "" : "Open",
                key: sent ? "choose" : "open", payload: item.id})
        }
        past.sort((left, right) => right.time - left.time)
        const today = new Date().toDateString()
        const recent = past.filter(item => new Date(item.time).toDateString() === today)
        const shown = (recent.length || running.length ? recent : past).slice(0, 8)
        for (const item of shown) {
            const date = new Date(item.time)
            item.when = !item.known ? "" : Qt.formatDateTime(date, date.toDateString() === today ? "HH:mm" : "d MMM")
        }
        return running.concat(shown)
    }
    readonly property bool timelineIsToday: activeTransfers.length > 0 || messages.length > 0
        || deviceHistory.some(entry => new Date(entry.at).toDateString() === new Date().toDateString())
    function runActivity(entry) {
        switch (entry.key) {
        case "cancel": action("cancel-transfer", [entry.payload]); break
        case "notifications": showView("Notifications"); break
        case "choose": files.open(); break
        case "open": action("received-file", [entry.payload]); break
        }
    }
    Timer { id: choiceTimer; interval: 1500; onTriggered: { window.chosenPermissions = ({}); window.loadView() } }
    Timer { id: feedbackTimer; interval: 7000; onTriggered: if (!window.failed) window.feedback = "" }
    Connections {
        target: plus
        function onDeviceRequested(id) {
            window.wantedId = id
            window.updateSelection()
            window.show()
            window.raise()
            window.requestActivate()
        }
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
            if (window.enabled("notifications")) plus.action("notifications", window.selectedId)
        }
        function onMediaChanged() {
            if (window.view === "Media" && window.phoneMedia && window.enabled("mprisremote")) plus.action("media", window.selectedId)
        }
        function onDesktopMediaChanged() { if (window.view === "Media" && !window.phoneMedia) window.refreshLocal() }
        function onActiveTransfersChanged() {
            if (window.sharing) plus.action("active-transfers", window.selectedId)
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
            if (error.length > 0) {
                if (verb === "permissions") window.chosenPermissions = ({})
                window.failed = true
                window.feedback = error
                return
            }
            if (verb === "permissions") {
                if (payload?.length !== undefined) window.permissions = payload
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
                window.notify("SMS submitted to your phone.")
            } else if (verb === "cancel-transfer") {
                window.action("active-transfers")
            } else if (verb === "received-file" && payload === true) {
                window.notify("This file can run as a program, so its folder was opened instead.")
            } else if (verb === "fingerprint") {
                details.body = payload
                details.open()
            } else if (verb === "send") {
                window.openFiles = []
                window.notify(payload.submitted + " file(s) submitted to the device.")
            } else if (verb === "dismiss" || verb === "reply") {
                window.action("notifications")
            } else if (verb === "accept" || verb === "unpair" || verb === "reject") {
                window.permissions = []
                window.messages = []
            } else if (verb === "ping" || verb === "ring" || verb === "clipboard" || verb === "link") {
                window.notify("Request sent.")
            } else if (verb === "destination") {
                if (typeof payload === "string") window.receiveDirectory = payload
                else {
                    window.notify("Download folder saved.")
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

    RowLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            id: sidebar
            Layout.fillHeight: true
            Layout.preferredWidth: window.width >= 840 ? 236 : 208
            color: design.sidebar
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: design.hairline }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    RowLayout {
                        anchors.left: parent.left; anchors.top: parent.top; anchors.leftMargin: 6; anchors.topMargin: 2
                        spacing: 10
                        Image { source: "qrc:/branding/dmon-plus.svg"; sourceSize: Qt.size(60, 60); Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
                        Label { text: "Dmon Plus"; font.pixelSize: 15; font.bold: true }
                    }
                    DragHandler { target: null; onActiveChanged: if (active) window.startSystemMove() }
                }
                ScrollView {
                    id: navigation
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: navigation.availableWidth
                        spacing: 4
                        Repeater {
                            model: window.devices
                            delegate: DmonButton {
                                required property var modelData
                                design: window.designTokens
                                Layout.fillWidth: true
                                variant: "device"
                                selected: window.selectedId === modelData.id && window.view !== "Discover"
                                online: modelData.isPaired && modelData.isReachable
                                alignLeft: true
                                glyph: ["phone", "tablet"].includes(modelData.type) ? modelData.type : "desktop"
                                text: modelData.name
                                detail: window.statusOf(modelData)
                                badge: modelData.battery === undefined ? "" : modelData.battery + "%"
                                onClicked: window.selectDevice(modelData.id)
                            }
                        }
                        DmonButton {
                            design: window.designTokens; Layout.fillWidth: true; alignLeft: true; variant: "nav"; glyph: "plus"
                            text: "Add device"; selected: window.view === "Discover"
                            onClicked: window.discover()
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 8; Layout.bottomMargin: 8; Layout.leftMargin: 6; Layout.rightMargin: 6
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
                                badge: {
                                    if (modelData.label === "Notifications" && window.messages.length) return String(window.messages.length)
                                    if (modelData.label !== "Transfers" || !window.activeTransfers.length) return ""
                                    const progress = window.activeTransfers[0].progress
                                    return progress === undefined ? "Active" : Math.round(progress * 100) + "%"
                                }
                                onClicked: window.showView(modelData.label)
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.leftMargin: 8
                    Layout.topMargin: 6
                    spacing: 8
                    DmonIcon { glyph: "lock"; ink: design.muted; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
                    Label { text: "Local connections only"; color: design.muted; font.pixelSize: window.width >= 840 ? 12 : 11; Layout.fillWidth: true; elide: Text.ElideRight }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            DragHandler { target: null; onActiveChanged: if (active) window.startSystemMove() }
            TapHandler { onDoubleTapped: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized() }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                DmonButton { design: window.designTokens; text: "Minimize"; glyph: "minimize"; variant: "icon"; onClicked: window.showMinimized() }
                DmonButton { design: window.designTokens; text: window.visibility === Window.Maximized ? "Restore" : "Maximize"; glyph: "maximize"; variant: "icon"; onClicked: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized() }
                DmonButton { design: window.designTokens; text: "Close"; glyph: "close"; variant: "icon"; onClicked: window.close() }
            }
        }
        ScrollView {
            id: content
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: design.inset
            Layout.rightMargin: design.inset
            contentWidth: availableWidth
            clip: true
            ColumnLayout {
                width: content.availableWidth
                spacing: design.spacing

                Label {
                    Layout.fillWidth: true
                    visible: String(plus.snapshot.error || "").length > 0
                    color: design.dangerInk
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
                ColumnLayout {
                    visible: window.view === "Overview"
                    Layout.fillWidth: true
                    Layout.bottomMargin: 16
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        text: window.headline()
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        font.pixelSize: content.width >= 560 ? 28 : 22
                        font.weight: Font.Bold
                        font.letterSpacing: -0.6
                        Accessible.role: Accessible.Heading
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 8
                        DmonIcon {
                            visible: window.ready && window.device.battery !== undefined
                            glyph: "battery"; ink: design.accentInk
                            Layout.preferredWidth: 19; Layout.preferredHeight: 19
                        }
                        Label { Layout.fillWidth: true; text: window.subline(); textFormat: Text.StyledText; wrapMode: Text.Wrap; color: design.muted; font.pixelSize: 14 }
                    }
                    Rectangle {
                        visible: !window.device?.isPaired
                        Layout.fillWidth: true
                        Layout.topMargin: 20
                        implicitHeight: pairing.implicitHeight + 40
                        radius: design.radius
                        color: design.surface
                        border.width: 1.65
                        border.color: design.accentInk
                        ColumnLayout {
                            id: pairing
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 20
                            spacing: 14
                            ColumnLayout {
                                visible: !!window.device?.verificationKey && !!(window.device.isPairRequested || window.device.isPairRequestedByPeer)
                                spacing: 2
                                Label { text: "Verification code"; color: design.muted; font.pixelSize: 12 }
                                Label { text: window.device?.verificationKey || ""; textFormat: Text.PlainText; font.pixelSize: 28; font.bold: true; font.letterSpacing: 2; color: design.accentInk }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                DmonButton {
                                    design: window.designTokens; prominent: true
                                    visible: !window.device || window.device.isPairRequested !== true || window.device.isPairRequestedByPeer === true
                                    enabled: !window.device || (window.managed && window.device.isReachable && (!window.device.isPairRequestedByPeer || !!window.device.verificationKey))
                                    glyph: !window.device ? "plus" : window.device.isPairRequestedByPeer ? "check" : "link"
                                    text: !window.device ? "Find devices" : window.device.isPairRequestedByPeer ? "Codes match, accept" : "Request pairing"
                                    onClicked: {
                                        if (!window.device) window.discover()
                                        else if (window.device.isPairRequestedByPeer) window.action("accept", [window.device.verificationKey])
                                        else window.action("pair")
                                    }
                                }
                                DmonButton { design: window.designTokens; variant: "outline"; visible: !!(window.device?.isPairRequested || window.device?.isPairRequestedByPeer); text: "Cancel"; onClicked: window.action("reject") }
                            }
                        }
                    }
                    CommandBox {
                        id: commandBox
                        visible: window.device?.isPaired === true
                        Layout.fillWidth: true
                        Layout.topMargin: 20
                        design: window.designTokens
                        deviceName: window.device?.name || ""
                        dropActive: windowDrop.containsDrag
                        commands: visible ? window.commandList() : []
                        onTriggered: command => window.runCommand(command)
                        onVisibleChanged: if (visible && !window.activeFocusControl) focusInput()
                    }
                    RowLayout {
                        visible: window.device?.isPaired === true
                        Layout.fillWidth: true
                        Layout.topMargin: 22
                        Layout.bottomMargin: 6
                        Label { text: window.timelineIsToday || !window.timeline.length ? "Today" : "Recent"; font.pixelSize: 15; font.bold: true; Layout.fillWidth: true; Accessible.role: Accessible.Heading }
                        Label { visible: window.enabled("notifications") && appearance.hideNotificationContent; text: "Notification text is hidden"; color: design.muted; font.pixelSize: 12 }
                    }
                    Label {
                        visible: window.device?.isPaired === true && window.timeline.length === 0
                        Layout.fillWidth: true
                        text: "Files you send and receive will show up here."
                        color: design.muted
                        wrapMode: Text.Wrap
                    }
                    Repeater {
                        model: window.device?.isPaired ? window.timeline : []
                        delegate: ActivityRow {
                            required property var modelData
                            required property int index
                            design: window.designTokens
                            entry: modelData
                            last: index === window.timeline.length - 1
                            onActivated: window.runActivity(modelData)
                        }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Transfers"
                    Layout.fillWidth: true
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Transfers"; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6; Layout.fillWidth: true }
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
                    visible: window.view === "Transfers"
                    Layout.fillWidth: true
                    implicitHeight: Math.max(122, history.implicitHeight + 24)
                    color: design.surface
                    radius: design.radius
                    border.width: 1
                    border.color: design.hairline
                    readonly property var records: window.deviceHistory.filter(entry => window.transferFilter === "All" || entry.direction === window.transferFilter.toLowerCase())
                    readonly property var currentJobs: window.activeTransfers.filter(entry => window.transferFilter === "All" || entry.direction === window.transferFilter.toLowerCase())
                    ColumnLayout {
                        id: history
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            DmonIcon { glyph: "transfer"; ink: design.accentInk; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
                            Label { text: "Transfer activity"; font.pixelSize: 15; font.bold: true }
                        }
                        Label {
                            visible: historyCard.records.length === 0 && historyCard.currentJobs.length === 0
                            text: window.transferFilter === "Received" ? "No files received from this device yet."
                                : window.enabled("share") ? "Drop files anywhere in this window to send them." : "No transfers yet"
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
                                design: window.designTokens; transfer: modelData; detailed: true
                                onOpened: window.action("received-file", [modelData.id])
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: window.view === "Discover"
                    Layout.fillWidth: true
                    spacing: 12
                    Label { text: "Discover devices"; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6 }
                    Label { Layout.fillWidth: true; text: "Choose a device in the sidebar or add an address on your network." + (plus.snapshot.name ? " This PC appears as " + plus.snapshot.name + "." : ""); color: design.muted; wrapMode: Text.Wrap }
                    RowLayout {
                        DmonField { id: address; design: window.designTokens; Layout.fillWidth: true; placeholderText: "Device IP address"; onAccepted: plus.action("address", "", [text.trim()]) }
                        DmonButton { design: window.designTokens; text: "Add address"; enabled: address.text.trim().length > 0; onClicked: plus.action("address", "", [address.text.trim()]) }
                        DmonButton { design: window.designTokens; text: "Refresh"; onClicked: plus.action("discover", "") }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Messages"
                    Layout.fillWidth: true
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Messages"; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6; Layout.fillWidth: true }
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
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Notifications"; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6; Layout.fillWidth: true }
                        DmonButton { design: window.designTokens; text: "Refresh"; glyph: "transfer"; enabled: window.enabled("notifications"); onClicked: window.action("notifications") }
                    }
                    FeatureGate {
                        visible: !window.enabled("notifications")
                        design: window.designTokens; glyph: "bell"; heading: "Phone notifications"
                        description: window.gateText("notifications", "notification sharing")
                        buttonText: window.gateButton("notifications", "notifications")
                        onActivated: window.useCapability("notifications")
                    }
                    DmonSwitch { design: window.designTokens; Layout.fillWidth: true; visible: window.enabled("notifications"); checked: appearance.hideNotificationContent; text: "Hide notification contents"; onToggled: appearance.hideNotificationContent = checked }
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
                    spacing: 12
                    Label { text: "Media"; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6 }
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
                    DmonPicker {
                        design: window.designTokens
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
                                    DmonIcon { visible: coverArt.status !== Image.Ready; anchors.centerIn: parent; width: 25; height: 25; ink: design.accentInk; glyph: "media" }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { Layout.fillWidth: true; text: mediaPage.state.title || "No track information"; textFormat: Text.PlainText; wrapMode: Text.Wrap; font.pixelSize: 17; font.bold: true }
                                    Label { Layout.fillWidth: true; visible: text !== ""; text: [mediaPage.state.artist, mediaPage.state.album].filter(value => !!value).join(" · "); textFormat: Text.PlainText; wrapMode: Text.Wrap; color: design.muted }
                                    Label { text: mediaPage.state.isPlaying ? "Playing" : "Idle or paused"; color: design.accentInk; font.pixelSize: 11 }
                                }
                            }
                            RowLayout {
                                DmonButton { design: window.designTokens; text: "Previous"; enabled: window.phoneMedia || !!mediaPage.state.canPrevious; onClicked: mediaPage.command("Previous") }
                                DmonButton { design: window.designTokens; prominent: true; text: mediaPage.state.isPlaying ? "Pause" : "Play"; enabled: window.phoneMedia || (mediaPage.state.isPlaying ? !!mediaPage.state.canPause : !!mediaPage.state.canPlay); onClicked: mediaPage.command(text) }
                                DmonButton { design: window.designTokens; text: "Next"; enabled: window.phoneMedia || !!mediaPage.state.canNext; onClicked: mediaPage.command("Next") }
                            }
                            DmonSlider {
                                design: window.designTokens
                                visible: mediaPage.state.canSeek === true && (mediaPage.state.length || 0) > 0
                                Layout.fillWidth: true; from: 0; to: mediaPage.state.length || 1; value: mediaPage.state.position || 0
                                Accessible.name: "Playback position"
                                onPressedChanged: if (!pressed && visible) mediaPage.command("position", Math.round(value).toString())
                            }
                            RowLayout {
                                visible: mediaPage.state.canVolume === true
                                Label { text: "Volume" }
                                DmonSlider {
                                    design: window.designTokens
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
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Phone mirroring"; Layout.fillWidth: true; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6 }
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
                        heading: "Use your phone from this PC"
                        description: "Works over a USB cable or Wi-Fi. For Wi-Fi without a cable, turn on Wireless debugging in the phone's Developer options and pair it once with a code."
                        buttonText: plus.mirror?.running || plus.mirror?.refreshing || plus.mirror?.waiting ? "" : "Pair with a code"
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
                        delegate: RowLayout {
                            id: target
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 10
                            DmonButton {
                                design: window.designTokens
                                Layout.fillWidth: true
                                variant: "tile"
                                glyph: target.modelData.cable ? "phone" : "network"
                                text: "Mirror " + target.modelData.name
                                detail: target.modelData.transport
                                enabled: plus.mirror?.running !== true && plus.mirror?.refreshing !== true
                                onClicked: plus.mirror.start(target.modelData.serial, {control: mirrorOptions.control, sound: mirrorOptions.sound, screenOff: mirrorOptions.screenOff})
                            }
                            DmonButton {
                                visible: target.modelData.canGoWireless === true
                                design: window.designTokens; variant: "outline"; glyph: "network"
                                text: plus.mirror?.waiting ? "Waiting for phone…" : "Use without cable"
                                enabled: plus.mirror?.running !== true && plus.mirror?.waiting !== true
                                onClicked: plus.mirror.goWireless(target.modelData.serial)
                            }
                        }
                    }
                    Rectangle {
                        visible: plus.mirror?.controlling === true
                        Layout.fillWidth: true; implicitHeight: phoneKeys.implicitHeight + 28; radius: design.radius; color: design.surface
                        border.width: 1; border.color: design.hairline
                        Flow {
                            id: phoneKeys
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                            spacing: 8
                            Repeater {
                                model: [{key: "back", glyph: "back", label: "Back"}, {key: "home", glyph: "circle", label: "Home"}, {key: "recents", glyph: "square", label: "Recent apps"},
                                    {key: "quieter", glyph: "quieter", label: "Volume down"}, {key: "louder", glyph: "louder", label: "Volume up"}, {key: "power", glyph: "power", label: "Power"}]
                                delegate: DmonButton {
                                    required property var modelData
                                    design: window.designTokens; variant: "outline"
                                    glyph: modelData.glyph; text: modelData.label
                                    onClicked: plus.mirror.press(modelData.key)
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: mirrorSettings.implicitHeight + 28; radius: design.radius; color: design.surface
                        border.width: 1; border.color: design.hairline
                        ColumnLayout {
                            id: mirrorSettings
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                            Label { text: plus.mirror?.running ? "Options for the next time you mirror" : "Options"; font.bold: true; font.pixelSize: 15 }
                            DmonSwitch { design: window.designTokens; Layout.fillWidth: true; text: "Control the phone with this mouse and keyboard"; checked: mirrorOptions.control; onToggled: mirrorOptions.control = checked }
                            DmonSwitch { design: window.designTokens; Layout.fillWidth: true; enabled: mirrorOptions.control; opacity: enabled ? 1 : 0.5; text: "Turn the phone's own screen off while mirroring"; checked: mirrorOptions.screenOff; onToggled: mirrorOptions.screenOff = checked }
                            DmonSwitch { design: window.designTokens; Layout.fillWidth: true; text: "Play the phone's sound on this PC"; checked: mirrorOptions.sound; onToggled: mirrorOptions.sound = checked }
                        }
                    }
                }
                ColumnLayout {
                    visible: window.view === "Settings"
                    Layout.fillWidth: true
                    spacing: 12
                    Label { text: "Settings"; font.pixelSize: 28; font.weight: Font.Bold; font.letterSpacing: -0.6 }
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: appearanceSettings.implicitHeight + 28; radius: design.radius; color: design.surface
                        border.width: 1; border.color: design.hairline
                        ColumnLayout {
                            id: appearanceSettings
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                            Label { text: "Appearance"; font.bold: true; font.pixelSize: 15 }
                            Label { Layout.fillWidth: true; text: plus.theme.name ? "Colours follow your Dmon theme, " + plus.theme.name + "." : "Colours follow your desktop."; color: design.muted; wrapMode: Text.Wrap }
                            DmonSwitch { design: window.designTokens; Layout.fillWidth: true; text: "Hide notification and message previews"; checked: appearance.hideNotificationContent; onToggled: appearance.hideNotificationContent = checked }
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
                            Label { visible: window.permissionsRefreshing && window.permissions.length === 0; text: "Reading device permissions…"; color: design.muted }
                            Repeater {
                                model: window.view === "Settings" ? window.permissionKeys : []
                                delegate: DmonSwitch {
                                    design: window.designTokens
                                    required property string modelData
                                    readonly property var entry: window.permissions.find(item => item.key === modelData)
                                    Layout.fillWidth: true
                                    text: entry?.label || ""
                                    checked: window.chosenPermissions[modelData] ?? entry?.enabled ?? false
                                    onToggled: window.choosePermission(modelData, checked)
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
        Rectangle {
            visible: window.feedback.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: design.inset; Layout.rightMargin: design.inset; Layout.bottomMargin: 14; Layout.topMargin: 8
            implicitHeight: Math.max(44, feedbackText.implicitHeight + 20)
            radius: 12
            color: design.raised
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14; anchors.rightMargin: 6
                spacing: 10
                DmonIcon { glyph: window.failed ? "close" : "check"; ink: window.failed ? design.dangerInk : design.accentInk; Layout.preferredWidth: 17; Layout.preferredHeight: 17 }
                Label {
                    id: feedbackText
                    Layout.fillWidth: true
                    text: window.feedback
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Accessible.role: Accessible.AlertMessage
                }
                DmonButton { design: window.designTokens; variant: "icon"; glyph: "close"; text: "Dismiss message"; onClicked: window.feedback = "" }
            }
        }
        }
    }
    DropArea {
        id: windowDrop
        anchors.fill: parent
        enabled: window.sharing
        onDropped: drop => { if (drop.hasUrls) { window.sendDropped(drop.urls); drop.acceptProposedAction() } }
        Rectangle {
            visible: windowDrop.containsDrag
            anchors.fill: parent
            color: "transparent"
            border.width: 2
            border.color: design.accentInk
            Rectangle {
                visible: window.view !== "Overview"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 24
                width: dropLabel.implicitWidth + 36; height: 46; radius: 14
                color: design.accent
                Label { id: dropLabel; anchors.centerIn: parent; text: "Drop to send to " + (window.device?.name || ""); textFormat: Text.PlainText; color: design.accentText; font.bold: true }
            }
        }
        Repeater {
            model: ["Ctrl+Shift+V", "Ctrl+B", "Ctrl+M", "Ctrl+R"]
            delegate: Item {
                required property string modelData
                Shortcut { sequence: modelData; enabled: window.view === "Overview" && window.device?.isPaired === true; onActivated: window.runShortcut(modelData) }
            }
        }
        Item { Shortcut { sequence: "Ctrl+K"; onActivated: window.showView("Overview") } }
    }

    FilePicker { id: files; design: window.designTokens; heading: window.device ? "Send files to " + window.device.name : "Send files"; onChosen: urls => plus.sendFiles(window.selectedId, urls) }
    FilePicker { id: folder; design: window.designTokens; folders: true; heading: "Choose download folder"; acceptText: "Use this folder"; start: window.receiveDirectory; onChosen: urls => plus.setDestination(window.selectedId, urls[0]) }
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
