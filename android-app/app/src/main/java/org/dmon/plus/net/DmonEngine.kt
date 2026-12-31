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
    val bg: Long = 0xFF0D0F12,
    val surface: Long = 0xFF161A20,
    val accent: Long = 0xFFB8FF4A,
    val text: Long = 0xFFF2F5F7,
    val muted: Long = 0xFF8C96A6,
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

data class EngineUiState(
    val deviceName: String = "",
    val running: Boolean = false,
    val peers: List<PeerUiState> = emptyList(),
    val customHosts: List<String> = emptyList(),
    val theme: DmonThemeColors = DmonThemeColors(),
    val events: List<String> = emptyList(),
)

class DmonEngine(private val context: Context) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val crypto = CryptoStore(context)
    private val trustStore = TrustStore(context)
    private val connections = ConcurrentHashMap<String, DeviceConnection>()
    private val pairRequestedByMe = ConcurrentHashMap.newKeySet<String>()
    private val pairRequestedByPeer = ConcurrentHashMap.newKeySet<String>()
    private val connecting = ConcurrentHashMap.newKeySet<String>()
    private var retryJob: Job? = null
    private var batteryReceiverRegistered = false

    private val _state = MutableStateFlow(
        EngineUiState(
            deviceName = localIdentity().deviceName,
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

    private val batteryReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context, intent: Intent) {
            for (conn in connections.values) {
                sendBattery(conn)
            }
        }
    }

    init {
        ensureNotificationChannels()
        refreshPeers()
    }

    fun localIdentity(): DeviceIdentity = DeviceIdentity.local(crypto.deviceId, discovery.tcpPort)

    fun start() {
        if (!_state.value.running) {
            discovery.start()
            registerBatteryReceiver()
            _state.update { it.copy(running = true) }
            addEvent("Discovery active on Wi-Fi")
        }
        scheduleDiscoveryBurst()
    }

    fun stop() {
        retryJob?.cancel()
        discovery.stop()
        unregisterBatteryReceiver()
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
        pairRequestedByMe.add(deviceId)
        conn.send(Packet(Packet.TYPE_PAIR, JSONObject().put("pair", true).put("timestamp", System.currentTimeMillis() / 1000)))
        refreshPeers()
    }

    fun acceptPair(deviceId: String) {
        val conn = connections[deviceId] ?: return
        saveTrusted(conn)
        pairRequestedByPeer.remove(deviceId)
        pairRequestedByMe.remove(deviceId)
        conn.send(Packet(Packet.TYPE_PAIR, JSONObject().put("pair", true).put("timestamp", System.currentTimeMillis() / 1000)))
        sendBattery(conn)
        addEvent("Paired with ${conn.peerIdentity.deviceName}")
        refreshPeers()
    }

    fun rejectPair(deviceId: String) {
        val conn = connections[deviceId]
        pairRequestedByPeer.remove(deviceId)
        pairRequestedByMe.remove(deviceId)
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
            addEvent("Clipboard sent to ${conn.peerIdentity.deviceName}")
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

    private fun scheduleDiscoveryBurst() {
        retryJob?.cancel()
        retryJob = scope.launch {
            discovery.broadcast()
            for (delayMs in longArrayOf(1_500L, 4_000L, 8_000L, 15_000L)) {
                delay(delayMs)
                if (!_state.value.running) return@launch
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
                )
                if (conn != null) {
                    registerConnection(conn)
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
            ) ?: return@launch
            registerConnection(conn)
        }
    }

    private fun registerConnection(conn: DeviceConnection) {
        val id = conn.peerIdentity.deviceId
        val previous = connections.put(id, conn)
        previous?.close()
        conn.remoteAddress.hostAddress?.let { host ->
            trustStore.updateAddress(id, host, conn.peerIdentity.tcpPort)
        }
        conn.start()
        if (trustStore.isTrusted(id)) {
            sendBattery(conn)
        }
        addEvent("Connected to ${conn.peerIdentity.deviceName}")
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
                        sendBattery(conn)
                        addEvent("Paired with ${conn.peerIdentity.deviceName}")
                    } else {
                        pairRequestedByPeer.add(id)
                        addEvent("Pair request from ${conn.peerIdentity.deviceName}")
                    }
                } else {
                    pairRequestedByMe.remove(id)
                    pairRequestedByPeer.remove(id)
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
                val content = packet.stringOrNull("content") ?: return
                val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                cm.setPrimaryClip(ClipData.newPlainText("Dmon Plus", content))
                addEvent("Clipboard updated from ${conn.peerIdentity.deviceName}")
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
                ringPhone()
                showNotification("Find phone", "${conn.peerIdentity.deviceName} is ringing this phone")
                addEvent("Ringing phone")
            }

            Packet.TYPE_DMON_THEME -> applyThemePacket(packet.body)
        }
    }

    private fun applyThemePacket(body: JSONObject) {
        fun parseHex(key: String, fallback: Long): Long {
            val raw = body.optString(key).trim().removePrefix("#")
            return when (raw.length) {
                6 -> ("FF$raw").toLongOrNull(16) ?: fallback
                8 -> raw.toLongOrNull(16) ?: fallback
                else -> fallback
            }
        }
        val current = _state.value.theme
        _state.update {
            it.copy(
                theme = DmonThemeColors(
                    bg = parseHex("bg", current.bg),
                    surface = parseHex("surface", current.surface),
                    accent = parseHex("accent", current.accent),
                    text = parseHex("text", current.text),
                    muted = parseHex("muted", current.muted),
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
                    verificationKey = crypto.verificationKey(conn.peerCertificate),
                )
            }
        }
        val sorted = merged.values.sortedWith(compareByDescending<PeerUiState> { it.online }.thenByDescending { it.paired }.thenBy { it.name })
        _state.update { it.copy(peers = sorted) }
    }

    private fun addEvent(message: String) {
        _state.update { state ->
            state.copy(events = (listOf(message) + state.events).take(20))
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

    companion object {
        const val CHANNEL_SERVICE = "dmon_plus_service"
        const val CHANNEL_EVENTS = "dmon_plus_events"
    }
}
