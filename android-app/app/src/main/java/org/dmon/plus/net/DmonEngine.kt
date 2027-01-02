// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.RingtoneManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import org.dmon.plus.R
import org.dmon.plus.protocol.CryptoStore
import org.dmon.plus.protocol.DeviceIdentity
import org.dmon.plus.protocol.Packet
import org.dmon.plus.protocol.TrustStore
import org.dmon.plus.protocol.TrustedPeer
import org.json.JSONObject
import java.net.InetAddress
import java.util.concurrent.ConcurrentHashMap

data class DmonThemeColors(
    val name: String = "Dmon Void",
    val isDark: Boolean = true,
    val bg: Long = 0xFF090B0E,
    val bg1: Long = 0xFF101419,
    val surface: Long = 0xFF181D24,
    val elevated: Long = 0xFF222831,
    val border: Long = 0xFF2A323C,
    val fg: Long = 0xFFF4F6F8,
    val fg2: Long = 0xFFA4ADB8,
    val accent: Long = 0xFFB8F53D,
    val onAccent: Long = 0xFF0B1003,
)

data class TransferRecord(
    val id: String,
    val name: String,
    val sizeBytes: Long,
    val direction: String,
    val deviceName: String,
    val timestampMs: Long,
    val uri: String? = null,
)

data class AlertRecord(
    val id: String,
    val title: String,
    val detail: String,
    val timestampMs: Long,
)

data class ClipboardEntry(
    val id: String,
    val text: String,
    val direction: String, // "sent" or "received"
    val deviceName: String,
    val timestampMs: Long,
)

data class RemoteMediaState(
    val player: String = "",
    val title: String = "",
    val artist: String = "",
    val isPlaying: Boolean = false,
)

data class PeerUiState(
    val id: String,
    val name: String,
    val type: String,
    val host: String?,
    val paired: Boolean,
    val online: Boolean,
    val pairRequestedByMe: Boolean = false,
    val pairRequestedByPeer: Boolean = false,
    val verificationKey: String? = null,
)

data class DesktopVolumeState(
    val name: String = "",
    val volume: Int = 50,
    val maxVolume: Int = 100,
    val muted: Boolean = false,
)

data class EngineUiState(
    val deviceName: String = "",
    val batteryPercent: Int = 100,
    val running: Boolean = false,
    val peers: List<PeerUiState> = emptyList(),
    val transfers: List<TransferRecord> = emptyList(),
    val clipboardHistory: List<ClipboardEntry> = emptyList(),
    val alerts: List<AlertRecord> = emptyList(),
    val customHosts: List<String> = emptyList(),
    val theme: DmonThemeColors = DmonThemeColors(),
    val followPcTheme: Boolean = true,
    val events: List<String> = emptyList(),
    val mediaAccessGranted: Boolean = false,
    val batteryUnrestricted: Boolean = false,
    val pluginPrefs: Map<String, Boolean> = emptyMap(),
    val remoteMedia: RemoteMediaState = RemoteMediaState(),
    val desktopVolume: DesktopVolumeState = DesktopVolumeState(),
    val ota: OtaState = OtaState(),
)

class DmonEngine(private val context: Context) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val crypto = CryptoStore(context)
    private val trustStore = TrustStore(context)
    private val connections = ConcurrentHashMap<String, DeviceConnection>()
    private val pairRequestedByMe = ConcurrentHashMap.newKeySet<String>()
    private val pairRequestedByPeer = ConcurrentHashMap.newKeySet<String>()
    private val pairingTimestamps = ConcurrentHashMap<String, Long>()
    private val connecting = ConcurrentHashMap.newKeySet<String>()
    private var retryJob: Job? = null
    private var batteryReceiverRegistered = false
    private var clipboardListenerRegistered = false
    @Volatile
    private var lastClipboardText: String = ""
    @Volatile
    private var lastClipboardUpdatedAtMs: Long = 0L
    private val clipboardManager by lazy {
        context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    }
    private val clipboardListener = ClipboardManager.OnPrimaryClipChangedListener {
        syncClipboardIfChanged()
    }

    private val _state = MutableStateFlow(
        EngineUiState(
            deviceName = DeviceIdentity.local(crypto.deviceId, Discovery.DEFAULT_PORT).deviceName,
            customHosts = trustStore.customHosts(),
        ),
    )
    val state: StateFlow<EngineUiState> = _state.asStateFlow()

    private val discovery = Discovery(
        context = context,
        scope = scope,
        localIdentity = { port -> DeviceIdentity.local(crypto.deviceId, port) },
        targetHosts = {
            (trustStore.all().mapNotNull { it.lastHost } + trustStore.customHosts()).distinct()
        },
        onUdpIdentity = ::handleUdpIdentity,
        onTcpAccepted = ::handleTcpAccepted,
    )

    private val transferPrefs = context.getSharedPreferences("dmon_plus_transfers", Context.MODE_PRIVATE)
    private val themePrefs = context.getSharedPreferences("dmon_plus_theme", Context.MODE_PRIVATE)
    private val pluginStorage = context.getSharedPreferences("dmon_plus_plugins", Context.MODE_PRIVATE)
    private val batteryReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context, intent: Intent) {
            updateLocalBattery(intent)
            for (conn in connections.values) {
                sendBattery(conn)
            }
        }
    }

    private val mediaBridge = MediaBridge(context) { packet ->
        if (!isPluginEnabled("phone-media")) return@MediaBridge
        for (conn in connections.values) {
            if (trustStore.isTrusted(conn.peerIdentity.deviceId)) {
                conn.send(packet)
            }
        }
    }

    init {
        ensureNotificationChannels()
        loadTransfers()
        loadThemePreference()
        loadPluginPreferences()
        updateLocalBattery(context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)))
        refreshPeers()
    }

    fun localIdentity(): DeviceIdentity {
        val customName = pluginStorage.getString("device_name", null)
        return DeviceIdentity.local(crypto.deviceId, discovery.tcpPort, customName)
    }

    fun setDeviceName(name: String) {
        val trimmed = name.trim()
        pluginStorage.edit().putString("device_name", trimmed).apply()
        _state.update { it.copy(deviceName = localIdentity().deviceName) }
    }

    fun isPluginEnabled(key: String): Boolean = _state.value.pluginPrefs[key] ?: true

    fun setPluginEnabled(key: String, enabled: Boolean) {
        pluginStorage.edit().putBoolean("plugin_$key", enabled).apply()
        _state.update { it.copy(pluginPrefs = it.pluginPrefs + (key to enabled)) }
        if (key == "phone-media" && enabled) {
            mediaBridge.refresh()
            mediaBridge.sendPlayerList()
        }
    }

    private fun loadPluginPreferences() {
        val keys = listOf("files", "clipboard", "notifications", "media-control", "desktop-volume", "phone-media", "ring", "find-desktop", "theme")
        val map = keys.associateWith { pluginStorage.getBoolean("plugin_$it", true) }
        val customName = pluginStorage.getString("device_name", null)
        _state.update {
            it.copy(
                pluginPrefs = map,
                deviceName = DeviceIdentity.local(crypto.deviceId, Discovery.DEFAULT_PORT, customName).deviceName,
            )
        }
    }

    fun onNotificationPosted(id: String, appName: String, title: String, text: String, timeMs: Long) {
        if (!isPluginEnabled("notifications")) return
        val ticker = if (title.isNotBlank() && text.isNotBlank()) "$title: $text" else title.ifBlank { text }
        val packet = Packet(
            type = Packet.TYPE_NOTIFICATION,
            body = JSONObject()
                .put("id", id)
                .put("appName", appName)
                .put("title", title)
                .put("text", text)
                .put("ticker", ticker)
                .put("time", timeMs.toString())
                .put("isClearable", true),
        )
        for (conn in connections.values) {
            if (trustStore.isTrusted(conn.peerIdentity.deviceId)) {
                conn.send(packet)
            }
        }
    }

    fun onNotificationRemoved(id: String) {
        if (!isPluginEnabled("notifications")) return
        val packet = Packet(
            type = Packet.TYPE_NOTIFICATION,
            body = JSONObject().put("id", id).put("isCancel", true),
        )
        for (conn in connections.values) {
            if (trustStore.isTrusted(conn.peerIdentity.deviceId)) {
                conn.send(packet)
            }
        }
    }

    fun requestDesktopVolume(deviceId: String) {
        val conn = connections[deviceId] ?: return
        conn.send(Packet(Packet.TYPE_SYSTEMVOLUME_REQUEST, JSONObject().put("requestSinks", true)))
    }

    fun setDesktopVolume(deviceId: String, volume: Int) {
        val conn = connections[deviceId] ?: return
        val sink = _state.value.desktopVolume.name.ifBlank { return }
        conn.send(Packet(Packet.TYPE_SYSTEMVOLUME_REQUEST, JSONObject().put("name", sink).put("volume", volume)))
        _state.update { it.copy(desktopVolume = it.desktopVolume.copy(volume = volume)) }
    }

    fun toggleDesktopMute(deviceId: String) {
        val conn = connections[deviceId] ?: return
        val sink = _state.value.desktopVolume.name.ifBlank { return }
        val next = !_state.value.desktopVolume.muted
        conn.send(Packet(Packet.TYPE_SYSTEMVOLUME_REQUEST, JSONObject().put("name", sink).put("muted", next)))
        _state.update { it.copy(desktopVolume = it.desktopVolume.copy(muted = next)) }
    }

    fun checkForUpdates() {
        if (_state.value.ota.checking || _state.value.ota.downloading) return
        _state.update { it.copy(ota = it.ota.copy(checking = true, status = "Checking GitHub…")) }
        scope.launch {
            val current = _state.value.ota.currentVersion
            val result = OtaUpdater.checkLatest(current)
            result.onSuccess { release ->
                if (release != null) {
                    _state.update {
                        it.copy(ota = it.ota.copy(checking = false, available = release, status = "Update available: v${release.version}"))
                    }
                    addEvent("Update v${release.version} available")
                } else {
                    _state.update {
                        it.copy(ota = it.ota.copy(checking = false, available = null, status = "Up to date (v$current)"))
                    }
                }
            }.onFailure { err ->
                _state.update {
                    it.copy(ota = it.ota.copy(checking = false, status = "Check failed: ${err.message}"))
                }
            }
        }
    }

    fun installUpdate() {
        val release = _state.value.ota.available ?: return
        if (_state.value.ota.downloading) return
        _state.update { it.copy(ota = it.ota.copy(downloading = true, progress = 0f, status = "Downloading v${release.version}…")) }
        scope.launch {
            val result = OtaUpdater.downloadAndInstall(context, release) { progress ->
                _state.update { it.copy(ota = it.ota.copy(progress = progress, status = "Downloading ${(progress * 100).toInt()}%")) }
            }
            result.onSuccess {
                _state.update { it.copy(ota = it.ota.copy(downloading = false, progress = 1f, status = "Opening installer…")) }
            }.onFailure { err ->
                _state.update { it.copy(ota = it.ota.copy(downloading = false, status = "Download failed: ${err.message}")) }
            }
        }
    }

    fun hasMediaAccess(): Boolean = mediaBridge.hasAccess()

    fun refreshMediaAccess() {
        val granted = mediaBridge.hasAccess()
        val pm = context.getSystemService(Context.POWER_SERVICE) as? android.os.PowerManager
        val unrestricted = pm?.isIgnoringBatteryOptimizations(context.packageName) ?: false
        _state.update { it.copy(mediaAccessGranted = granted, batteryUnrestricted = unrestricted) }
        if (granted) {
            mediaBridge.start()
            if (isPluginEnabled("phone-media")) {
                mediaBridge.sendPlayerList()
            }
        }
    }

    fun start() {
        if (!_state.value.running) {
            discovery.start()
            registerBatteryReceiver()
            registerClipboardListener()
            refreshMediaAccess()
            _state.update { it.copy(running = true) }
            addEvent("Discovery active on Wi-Fi")
        }
        scheduleDiscoveryBurst()
    }

    fun stop() {
        retryJob?.cancel()
        mediaBridge.stop()
        discovery.stop()
        unregisterBatteryReceiver()
        unregisterClipboardListener()
        connections.values.toList().forEach { it.close() }
        connections.clear()
        _state.update { it.copy(running = false) }
    }

    fun onNetworkChanged() {
        if (!_state.value.running) {
            start()
            return
        }
        discovery.restartMdns()
        scheduleDiscoveryBurst()
        addEvent("Wi-Fi changed — reconnecting")
    }

    fun discoverNow() {
        if (!_state.value.running) {
            start()
            return
        }
        discovery.restartMdns()
        discovery.broadcast()
        scheduleDiscoveryBurst()
    }

    fun connectToHost(host: String) {
        val trimmed = host.trim()
        if (trimmed.isEmpty()) return
        trustStore.addCustomHost(trimmed)
        _state.update { it.copy(customHosts = trustStore.customHosts()) }
        discovery.broadcast(listOf(trimmed))
        addEvent("Probing $trimmed")
    }

    fun removeCustomHost(host: String) {
        trustStore.removeCustomHost(host)
        _state.update { it.copy(customHosts = trustStore.customHosts()) }
    }

    fun requestPair(deviceId: String) {
        val conn = connections[deviceId] ?: return
        val ts = System.currentTimeMillis() / 1000L
        pairingTimestamps[deviceId] = ts
        pairRequestedByMe.add(deviceId)
        conn.send(Packet(Packet.TYPE_PAIR, JSONObject().put("pair", true).put("timestamp", ts)))
        refreshPeers()
    }

    fun acceptPair(deviceId: String) {
        val conn = connections[deviceId] ?: return
        saveTrusted(conn)
        pairRequestedByPeer.remove(deviceId)
        pairRequestedByMe.remove(deviceId)
        pairingTimestamps.remove(deviceId)
        conn.send(Packet(Packet.TYPE_PAIR, JSONObject().put("pair", true)))
        sendBattery(conn)
        mediaBridge.refresh()
        mediaBridge.sendPlayerList()
        if (_state.value.followPcTheme) {
            conn.send(Packet(Packet.TYPE_DMON_THEME))
        }
        addEvent("Paired with ${conn.peerIdentity.deviceName}")
        refreshPeers()
    }

    fun rejectPair(deviceId: String) {
        val conn = connections[deviceId]
        pairRequestedByPeer.remove(deviceId)
        pairRequestedByMe.remove(deviceId)
        pairingTimestamps.remove(deviceId)
        conn?.send(Packet(Packet.TYPE_PAIR, JSONObject().put("pair", false)))
        refreshPeers()
    }

    fun unpair(deviceId: String) {
        connections[deviceId]?.send(Packet(Packet.TYPE_PAIR, JSONObject().put("pair", false)))
        trustStore.remove(deviceId)
        pairRequestedByMe.remove(deviceId)
        pairRequestedByPeer.remove(deviceId)
        connections[deviceId]?.close()
        addEvent("Unpaired device")
        refreshPeers()
    }

    fun ping(deviceId: String) {
        val conn = connections[deviceId] ?: return
        if (conn.send(Packet(Packet.TYPE_PING, JSONObject().put("message", "Ping from Dmon Plus")))) {
            addEvent("Ping sent to ${conn.peerIdentity.deviceName}")
        }
    }

    fun sendClipboard(deviceId: String, text: String? = null) {
        val conn = connections[deviceId] ?: return
        val content = text ?: runCatching {
            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            cm.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString()
        }.getOrNull()
        if (content.isNullOrEmpty()) {
            addEvent("Clipboard is empty")
            return
        }
        if (conn.send(Packet(Packet.TYPE_CLIPBOARD, JSONObject().put("content", content)))) {
            lastClipboardText = content
            lastClipboardUpdatedAtMs = System.currentTimeMillis()
            recordClipboard(content, "sent", conn.peerIdentity.deviceName)
            addEvent("Clipboard sent to ${conn.peerIdentity.deviceName}")
        }
    }

    fun syncClipboardIfChanged() {
        if (!isPluginEnabled("clipboard")) return
        val text = runCatching {
            clipboardManager.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString()
        }.getOrNull() ?: return
        if (text.isEmpty() || text == lastClipboardText) return
        lastClipboardText = text
        lastClipboardUpdatedAtMs = System.currentTimeMillis()
        for (conn in connections.values) {
            if (trustStore.isTrusted(conn.peerIdentity.deviceId)) {
                conn.send(Packet(Packet.TYPE_CLIPBOARD, JSONObject().put("content", text)))
                recordClipboard(text, "sent", conn.peerIdentity.deviceName)
                addEvent("Clipboard sent to ${conn.peerIdentity.deviceName}")
            }
        }
    }

    fun copyToLocalClipboard(text: String) {
        lastClipboardText = text
        clipboardManager.setPrimaryClip(ClipData.newPlainText("Dmon Plus", text))
        addEvent("Copied to phone clipboard")
    }

    fun clearClipboardHistory() {
        _state.update { it.copy(clipboardHistory = emptyList()) }
    }

    private fun recordClipboard(text: String, direction: String, deviceName: String) {
        val entry = ClipboardEntry(
            id = "${System.currentTimeMillis()}-${text.hashCode()}",
            text = text,
            direction = direction,
            deviceName = deviceName,
            timestampMs = System.currentTimeMillis(),
        )
        _state.update { state ->
            val filtered = state.clipboardHistory.filterNot { it.text == text && it.direction == direction }
            state.copy(clipboardHistory = (listOf(entry) + filtered).take(40))
        }
    }

    fun sendLink(deviceId: String, url: String) {
        val conn = connections[deviceId] ?: return
        val trimmed = url.trim()
        if (!trimmed.startsWith("http://") && !trimmed.startsWith("https://")) {
            addEvent("Enter a full http:// or https:// link")
            return
        }
        if (conn.send(Packet(Packet.TYPE_SHARE_REQUEST, JSONObject().put("url", trimmed)))) {
            addEvent("Link sent to ${conn.peerIdentity.deviceName}")
        }
    }

    fun sendFile(deviceId: String, uri: Uri) {
        connections[deviceId]?.sendFile(uri)
    }

    fun ringPeer(deviceId: String) {
        val conn = connections[deviceId] ?: return
        conn.send(Packet(Packet.TYPE_FIND_PHONE))
        addEvent("Ringing ${conn.peerIdentity.deviceName}")
    }

    fun sendMediaAction(deviceId: String, action: String) {
        val conn = connections[deviceId] ?: return
        val body = JSONObject().put("action", action)
        val player = _state.value.remoteMedia.player
        if (player.isNotBlank()) body.put("player", player)
        conn.send(Packet(Packet.TYPE_MPRIS_REQUEST, body))
    }

    fun requestRemoteMedia(deviceId: String) {
        val conn = connections[deviceId] ?: return
        conn.send(Packet(Packet.TYPE_MPRIS_REQUEST, JSONObject().put("requestPlayerList", true)))
    }

    fun clearTransfers() {
        transferPrefs.edit().remove("history").apply()
        _state.update { it.copy(transfers = emptyList()) }
    }

    fun encryptionInfo(deviceId: String): String {
        val conn = connections[deviceId]
        val cert = conn?.peerCertificate ?: trustStore.get(deviceId)?.certificate ?: return "Unavailable"
        return crypto.verificationKey(cert)
    }

    private fun recordTransfer(name: String, sizeBytes: Long, direction: String, deviceName: String, uri: String?) {
        val rec = TransferRecord(
            id = "${System.currentTimeMillis()}-${name.hashCode()}",
            name = name,
            sizeBytes = sizeBytes,
            direction = direction,
            deviceName = deviceName,
            timestampMs = System.currentTimeMillis(),
            uri = uri,
        )
        _state.update { state ->
            val next = (listOf(rec) + state.transfers).take(100)
            saveTransfers(next)
            state.copy(transfers = next)
        }
    }

    private fun loadTransfers() {
        val raw = transferPrefs.getString("history", null) ?: return
        runCatching {
            val arr = org.json.JSONArray(raw)
            val list = buildList {
                for (i in 0 until arr.length()) {
                    val o = arr.getJSONObject(i)
                    add(
                        TransferRecord(
                            id = o.optString("id"),
                            name = o.optString("name"),
                            sizeBytes = o.optLong("size", 0L),
                            direction = o.optString("dir", "received"),
                            deviceName = o.optString("dev", "PC"),
                            timestampMs = o.optLong("ts", 0L),
                            uri = o.optString("uri").takeIf { it.isNotBlank() },
                        ),
                    )
                }
            }
            _state.update { it.copy(transfers = list) }
        }
    }

    private fun saveTransfers(list: List<TransferRecord>) {
        val arr = org.json.JSONArray()
        for (r in list) {
            arr.put(
                JSONObject()
                    .put("id", r.id)
                    .put("name", r.name)
                    .put("size", r.sizeBytes)
                    .put("dir", r.direction)
                    .put("dev", r.deviceName)
                    .put("ts", r.timestampMs)
                    .put("uri", r.uri ?: ""),
            )
        }
        transferPrefs.edit().putString("history", arr.toString()).apply()
    }

    private fun updateLocalBattery(intent: Intent?) {
        intent ?: return
        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100).coerceAtLeast(1)
        if (level >= 0) {
            _state.update { it.copy(batteryPercent = ((level * 100) / scale).coerceIn(0, 100)) }
        }
    }

    private fun allPairedOnline(): Boolean {
        val trusted = trustStore.all()
        return trusted.isNotEmpty() && trusted.all { peer ->
            connections[peer.id]?.let { !it.isClosed } == true
        }
    }

    private fun scheduleDiscoveryBurst() {
        retryJob?.cancel()
        if (allPairedOnline()) return
        retryJob = scope.launch {
            discovery.broadcast()
            for (delayMs in longArrayOf(2_000L, 5_000L, 10_000L, 20_000L)) {
                delay(delayMs)
                if (!_state.value.running || allPairedOnline()) return@launch
                discovery.broadcast()
            }
        }
    }

    private fun handleUdpIdentity(identity: DeviceIdentity, sender: InetAddress) {
        if (identity.deviceId == crypto.deviceId) return
        if (connections.containsKey(identity.deviceId)) return
        if (!connecting.add(identity.deviceId)) return
        scope.launch {
            try {
                val conn = DeviceConnection.fromOutgoingTcp(
                    address = sender,
                    peerIdentity = identity,
                    context = context,
                    scope = scope,
                    crypto = crypto,
                    trustStore = trustStore,
                    localIdentity = ::localIdentity,
                    onPacket = ::handlePacket,
                    onClosed = ::handleClosed,
                    onLog = ::addEvent,
                    onTransfer = ::recordTransfer,
                )
                if (conn != null) {
                    registerConnection(conn, replaceExisting = false)
                }
            } finally {
                connecting.remove(identity.deviceId)
            }
        }
    }

    private fun handleTcpAccepted(socket: java.net.Socket) {
        scope.launch {
            val conn = DeviceConnection.fromIncomingTcp(
                rawSocket = socket,
                context = context,
                scope = scope,
                crypto = crypto,
                trustStore = trustStore,
                localIdentity = ::localIdentity,
                onPacket = ::handlePacket,
                onClosed = ::handleClosed,
                onLog = ::addEvent,
                onTransfer = ::recordTransfer,
            ) ?: return@launch
            registerConnection(conn, replaceExisting = true)
        }
    }

    private fun registerConnection(conn: DeviceConnection, replaceExisting: Boolean = false) {
        val id = conn.peerIdentity.deviceId
        val existing = connections[id]
        if (existing != null && !existing.isClosed) {
            if (!replaceExisting) {
                conn.close()
                return
            }
            connections.remove(id, existing)
            existing.close()
        }
        connections[id] = conn
        retryJob?.cancel()
        conn.remoteAddress.hostAddress?.let { host ->
            trustStore.updateAddress(id, host, conn.peerIdentity.tcpPort)
        }
        conn.start()
        if (trustStore.isTrusted(id)) {
            sendBattery(conn)
            mediaBridge.refresh()
            mediaBridge.sendPlayerList()
            if (_state.value.followPcTheme) {
                conn.send(Packet(Packet.TYPE_DMON_THEME))
            }
            if (isPluginEnabled("clipboard") && lastClipboardText.isNotEmpty() && lastClipboardUpdatedAtMs > 0L) {
                conn.send(
                    Packet(
                        Packet.TYPE_CLIPBOARD_CONNECT,
                        JSONObject().put("content", lastClipboardText).put("timestamp", lastClipboardUpdatedAtMs),
                    ),
                )
            }
        }
        if (existing == null || existing.isClosed) {
            addEvent("Connected to ${conn.peerIdentity.deviceName}")
        }
        refreshPeers()
    }

    private fun handleClosed(conn: DeviceConnection) {
        val id = conn.peerIdentity.deviceId
        if (connections.remove(id, conn)) {
            val wasTrusted = trustStore.isTrusted(id)
            addEvent("Disconnected from ${conn.peerIdentity.deviceName}")
            refreshPeers()
            if (wasTrusted && _state.value.running) {
                scheduleDiscoveryBurst()
            }
        }
    }

    private fun handlePacket(conn: DeviceConnection, packet: Packet) {
        val id = conn.peerIdentity.deviceId
        when (packet.type) {
            Packet.TYPE_PAIR -> {
                val wantsPair = packet.body.optBoolean("pair", false)
                if (wantsPair) {
                    if (pairRequestedByMe.remove(id) || trustStore.isTrusted(id)) {
                        saveTrusted(conn)
                        pairingTimestamps.remove(id)
                        sendBattery(conn)
                        mediaBridge.refresh()
                        mediaBridge.sendPlayerList()
                        if (_state.value.followPcTheme) {
                            conn.send(Packet(Packet.TYPE_DMON_THEME))
                        }
                        addEvent("Paired with ${conn.peerIdentity.deviceName}")
                    } else {
                        val ts = packet.body.optLong("timestamp", 0L)
                        if (ts > 0L) pairingTimestamps[id] = ts
                        pairRequestedByPeer.add(id)
                        addEvent("Pair request from ${conn.peerIdentity.deviceName}")
                    }
                } else {
                    pairRequestedByMe.remove(id)
                    pairRequestedByPeer.remove(id)
                    pairingTimestamps.remove(id)
                    trustStore.remove(id)
                    addEvent("${conn.peerIdentity.deviceName} unpaired")
                }
                refreshPeers()
            }

            Packet.TYPE_PING -> {
                val message = packet.stringOrNull("message") ?: "Ping"
                showNotification(conn.peerIdentity.deviceName, message)
                addEvent("${conn.peerIdentity.deviceName}: $message")
            }

            Packet.TYPE_BATTERY_REQUEST -> sendBattery(conn)

            Packet.TYPE_CLIPBOARD -> {
                if (!isPluginEnabled("clipboard")) return
                val content = packet.stringOrNull("content") ?: return
                lastClipboardText = content
                lastClipboardUpdatedAtMs = System.currentTimeMillis()
                clipboardManager.setPrimaryClip(ClipData.newPlainText("Dmon Plus", content))
                recordClipboard(content, "received", conn.peerIdentity.deviceName)
                addEvent("Clipboard updated from ${conn.peerIdentity.deviceName}")
            }

            Packet.TYPE_CLIPBOARD_CONNECT -> {
                if (!isPluginEnabled("clipboard")) return
                val ts = packet.body.optLong("timestamp", 0L)
                if (ts <= 0L || ts < lastClipboardUpdatedAtMs) return
                val content = packet.stringOrNull("content") ?: return
                if (content.isEmpty() || content == lastClipboardText) return
                lastClipboardText = content
                lastClipboardUpdatedAtMs = ts
                clipboardManager.setPrimaryClip(ClipData.newPlainText("Dmon Plus", content))
                recordClipboard(content, "received", conn.peerIdentity.deviceName)
                addEvent("Clipboard synced from ${conn.peerIdentity.deviceName}")
            }

            Packet.TYPE_SHARE_REQUEST -> {
                val url = packet.stringOrNull("url")
                if (!url.isNullOrBlank()) {
                    showNotification("Link from ${conn.peerIdentity.deviceName}", url)
                    addEvent("Link received: $url")
                } else if (packet.payloadTransferInfo != null) {
                    conn.receiveFile(packet)
                }
            }

            Packet.TYPE_FIND_PHONE -> {
                if (!isPluginEnabled("ring")) return
                ringPhone()
                showNotification("Find phone", "${conn.peerIdentity.deviceName} is ringing this phone")
                addEvent("Ringing phone")
            }

            Packet.TYPE_MPRIS_REQUEST -> {
                if (isPluginEnabled("phone-media")) mediaBridge.handleRequest(packet)
            }

            Packet.TYPE_MPRIS -> {
                if (!isPluginEnabled("media-control")) return
                val player = packet.stringOrNull("player")
                    ?: packet.stringList("playerList").firstOrNull()
                    ?: _state.value.remoteMedia.player
                val title = packet.stringOrNull("title") ?: packet.stringOrNull("nowPlaying") ?: _state.value.remoteMedia.title
                val artist = packet.stringOrNull("artist") ?: _state.value.remoteMedia.artist
                val playing = if (packet.body.has("isPlaying")) packet.body.optBoolean("isPlaying") else _state.value.remoteMedia.isPlaying
                _state.update {
                    it.copy(remoteMedia = RemoteMediaState(player = player, title = title, artist = artist, isPlaying = playing))
                }
            }

            Packet.TYPE_SYSTEMVOLUME -> {
                if (!isPluginEnabled("desktop-volume")) return
                val sinks = packet.body.optJSONArray("sinkList")
                if (sinks != null && sinks.length() > 0) {
                    val chosen = (0 until sinks.length()).map { sinks.getJSONObject(it) }
                        .firstOrNull { it.optBoolean("enabled", false) } ?: sinks.getJSONObject(0)
                    _state.update {
                        it.copy(
                            desktopVolume = DesktopVolumeState(
                                name = chosen.optString("name"),
                                volume = chosen.optInt("volume", 50),
                                maxVolume = chosen.optInt("maxVolume", 100).coerceAtLeast(1),
                                muted = chosen.optBoolean("muted", false),
                            ),
                        )
                    }
                } else if (packet.body.has("name")) {
                    val current = _state.value.desktopVolume
                    _state.update {
                        it.copy(
                            desktopVolume = DesktopVolumeState(
                                name = packet.body.optString("name", current.name),
                                volume = packet.body.optInt("volume", current.volume),
                                maxVolume = current.maxVolume,
                                muted = packet.body.optBoolean("muted", current.muted),
                            ),
                        )
                    }
                }
            }

            Packet.TYPE_DMON_THEME -> applyThemePacket(packet.body)
        }
    }

    fun setTheme(theme: DmonThemeColors) {
        themePrefs.edit().putString("theme_name", theme.name).putBoolean("follow_pc", false).apply()
        _state.update { it.copy(theme = theme, followPcTheme = false) }
    }

    fun setFollowPcTheme(enabled: Boolean) {
        themePrefs.edit().putBoolean("follow_pc", enabled).apply()
        _state.update { it.copy(followPcTheme = enabled) }
        if (enabled) {
            for (conn in connections.values) {
                if (trustStore.isTrusted(conn.peerIdentity.deviceId)) {
                    conn.send(Packet(Packet.TYPE_DMON_THEME))
                }
            }
        }
    }

    private fun loadThemePreference() {
        val follow = themePrefs.getBoolean("follow_pc", true)
        val savedName = themePrefs.getString("theme_name", null)
        val found = org.dmon.plus.ui.DmonThemes.firstOrNull { it.name == savedName }
        _state.update {
            it.copy(
                theme = found ?: it.theme,
                followPcTheme = follow,
            )
        }
    }

    private fun applyThemePacket(body: JSONObject) {
        if (!_state.value.followPcTheme) return
        val source = when {
            body.has("colors") -> body.optJSONObject("colors") ?: body
            body.has("theme") -> {
                val raw = body.optString("theme")
                runCatching { JSONObject(raw) }.getOrNull()?.let { it.optJSONObject("colors") ?: it } ?: body
            }
            else -> body
        }
        val modeSource = body.optJSONObject("theme")
            ?: runCatching { JSONObject(body.optString("theme")) }.getOrNull()
            ?: body
        fun parseHex(keys: List<String>, fallback: Long): Long {
            for (key in keys) {
                val raw = source.optString(key).trim().removePrefix("#")
                val parsed = when (raw.length) {
                    6 -> ("FF$raw").toLongOrNull(16)
                    8 -> raw.toLongOrNull(16)
                    else -> null
                }
                if (parsed != null) return parsed
            }
            return fallback
        }
        val current = _state.value.theme
        val mode = modeSource.optString("mode", if (current.isDark) "dark" else "light")
        val themeName = modeSource.optString("name", current.name).ifBlank { current.name }
        _state.update {
            it.copy(
                theme = DmonThemeColors(
                    name = themeName,
                    isDark = mode != "light",
                    bg = parseHex(listOf("bg0", "bg"), current.bg),
                    bg1 = parseHex(listOf("bg1", "bg"), current.bg1),
                    surface = parseHex(listOf("surface"), current.surface),
                    elevated = parseHex(listOf("elevated", "surface"), current.elevated),
                    border = parseHex(listOf("border"), current.border),
                    fg = parseHex(listOf("fg", "text"), current.fg),
                    fg2 = parseHex(listOf("fg2", "fg3", "muted"), current.fg2),
                    accent = parseHex(listOf("accent"), current.accent),
                    onAccent = parseHex(listOf("on_accent"), current.onAccent),
                ),
            )
        }
    }

    private fun saveTrusted(conn: DeviceConnection) {
        trustStore.save(
            TrustedPeer(
                id = conn.peerIdentity.deviceId,
                name = conn.peerIdentity.deviceName,
                type = conn.peerIdentity.deviceType,
                certificate = conn.peerCertificate,
                lastHost = conn.remoteAddress.hostAddress,
                lastPort = conn.peerIdentity.tcpPort,
            ),
        )
    }

    private fun sendBattery(conn: DeviceConnection) {
        val intent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return
        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100).coerceAtLeast(1)
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
        val pct = if (level >= 0) (level * 100) / scale else return
        conn.send(
            Packet(
                type = Packet.TYPE_BATTERY,
                body = JSONObject()
                    .put("currentCharge", pct)
                    .put("isCharging", charging)
                    .put("thresholdEvent", 0),
            ),
        )
    }

    private fun ringPhone() {
        runCatching {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            RingtoneManager.getRingtone(context, uri)?.play()
        }
        runCatching {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vibrator.vibrate(VibrationEffect.createOneShot(700, VibrationEffect.DEFAULT_AMPLITUDE))
        }
    }

    private fun ensureNotificationChannels() {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_SERVICE, context.getString(R.string.service_channel_name), NotificationManager.IMPORTANCE_LOW),
        )
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_EVENTS, context.getString(R.string.events_channel_name), NotificationManager.IMPORTANCE_DEFAULT),
        )
    }

    private fun showNotification(title: String, text: String) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val note = NotificationCompat.Builder(context, CHANNEL_EVENTS)
            .setSmallIcon(R.drawable.dmon_plus_foreground)
            .setContentTitle(title)
            .setContentText(text)
            .setAutoCancel(true)
            .build()
        nm.notify((System.currentTimeMillis() % 100_000).toInt(), note)
    }

    private fun refreshPeers() {
        val merged = linkedMapOf<String, PeerUiState>()
        for (peer in trustStore.all()) {
            val conn = connections[peer.id]
            merged[peer.id] = PeerUiState(
                id = peer.id,
                name = conn?.peerIdentity?.deviceName ?: peer.name,
                type = conn?.peerIdentity?.deviceType ?: peer.type,
                host = conn?.remoteAddress?.hostAddress ?: peer.lastHost,
                paired = true,
                online = conn != null,
            )
        }
        for ((id, conn) in connections) {
            if (!merged.containsKey(id)) {
                merged[id] = PeerUiState(
                    id = id,
                    name = conn.peerIdentity.deviceName,
                    type = conn.peerIdentity.deviceType,
                    host = conn.remoteAddress.hostAddress,
                    paired = false,
                    online = true,
                    pairRequestedByMe = pairRequestedByMe.contains(id),
                    pairRequestedByPeer = pairRequestedByPeer.contains(id),
                    verificationKey = crypto.verificationKey(conn.peerCertificate, pairingTimestamps[id]),
                )
            }
        }
        val sorted = merged.values.sortedWith(compareByDescending<PeerUiState> { it.online }.thenByDescending { it.paired }.thenBy { it.name })
        _state.update { it.copy(peers = sorted) }
    }

    private fun addEvent(message: String) {
        val alert = AlertRecord(
            id = "${System.currentTimeMillis()}-${message.hashCode()}",
            title = message,
            detail = "",
            timestampMs = System.currentTimeMillis(),
        )
        _state.update { state ->
            state.copy(
                events = (listOf(message) + state.events).take(20),
                alerts = (listOf(alert) + state.alerts).take(50),
            )
        }
    }

    private fun registerBatteryReceiver() {
        if (batteryReceiverRegistered) return
        context.registerReceiver(batteryReceiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        batteryReceiverRegistered = true
    }

    private fun unregisterBatteryReceiver() {
        if (!batteryReceiverRegistered) return
        runCatching { context.unregisterReceiver(batteryReceiver) }
        batteryReceiverRegistered = false
    }

    private fun registerClipboardListener() {
        if (clipboardListenerRegistered) return
        runCatching {
            clipboardManager.addPrimaryClipChangedListener(clipboardListener)
            clipboardListenerRegistered = true
        }
    }

    private fun unregisterClipboardListener() {
        if (!clipboardListenerRegistered) return
        runCatching { clipboardManager.removePrimaryClipChangedListener(clipboardListener) }
        clipboardListenerRegistered = false
    }

    companion object {
        const val CHANNEL_SERVICE = "dmon_plus_service"
        const val CHANNEL_EVENTS = "dmon_plus_events"
    }
}
