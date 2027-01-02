// SPDX-License-Identifier: MIT
package org.dmon.plus.protocol

import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

data class DeviceIdentity(
    val deviceId: String,
    val deviceName: String,
    val deviceType: String,
    val protocolVersion: Int,
    val tcpPort: Int,
    val incomingCapabilities: List<String>,
    val outgoingCapabilities: List<String>,
) {
    fun toPacket(): Packet {
        val body = JSONObject()
            .put("deviceId", deviceId)
            .put("deviceName", deviceName)
            .put("deviceType", deviceType)
            .put("protocolVersion", protocolVersion)
            .put("tcpPort", tcpPort)
            .put("incomingCapabilities", JSONArray(incomingCapabilities))
            .put("outgoingCapabilities", JSONArray(outgoingCapabilities))
        return Packet(type = Packet.TYPE_IDENTITY, body = body)
    }

    companion object {
        val INCOMING_CAPABILITIES = listOf(
            Packet.TYPE_PING,
            Packet.TYPE_BATTERY_REQUEST,
            Packet.TYPE_CLIPBOARD,
            Packet.TYPE_CLIPBOARD_CONNECT,
            Packet.TYPE_SHARE_REQUEST,
            Packet.TYPE_FIND_PHONE,
            Packet.TYPE_NOTIFICATION_REQUEST,
            Packet.TYPE_MPRIS,
            Packet.TYPE_MPRIS_REQUEST,
            Packet.TYPE_SYSTEMVOLUME,
            Packet.TYPE_DMON_THEME,
        )

        val OUTGOING_CAPABILITIES = listOf(
            Packet.TYPE_PING,
            Packet.TYPE_BATTERY,
            Packet.TYPE_CLIPBOARD,
            Packet.TYPE_CLIPBOARD_CONNECT,
            Packet.TYPE_SHARE_REQUEST,
            Packet.TYPE_FIND_PHONE,
            Packet.TYPE_NOTIFICATION,
            Packet.TYPE_MPRIS,
            Packet.TYPE_MPRIS_REQUEST,
            Packet.TYPE_SYSTEMVOLUME_REQUEST,
        )

        fun local(deviceId: String, tcpPort: Int, customName: String? = null): DeviceIdentity {
            val name = customName?.takeIf { it.isNotBlank() }
                ?: Build.MODEL?.takeIf { it.isNotBlank() }
                ?: "Dmon Phone"
            return DeviceIdentity(
                deviceId = deviceId,
                deviceName = name,
                deviceType = "phone",
                protocolVersion = Packet.PROTOCOL_VERSION,
                tcpPort = tcpPort,
                incomingCapabilities = INCOMING_CAPABILITIES,
                outgoingCapabilities = OUTGOING_CAPABILITIES,
            )
        }

        fun fromPacket(packet: Packet): DeviceIdentity? {
            if (packet.type != Packet.TYPE_IDENTITY) return null
            val id = packet.stringOrNull("deviceId") ?: return null
            if (!Regex("^[a-zA-Z0-9_-]{1,128}$").matches(id)) return null
            val name = packet.stringOrNull("deviceName") ?: id
            val type = packet.stringOrNull("deviceType") ?: "desktop"
            val proto = packet.body.optInt("protocolVersion", 0)
            val port = packet.body.optInt("tcpPort", 1716)
            if (port !in 1716..1764) return null
            return DeviceIdentity(
                deviceId = id,
                deviceName = name,
                deviceType = type,
                protocolVersion = proto,
                tcpPort = port,
                incomingCapabilities = packet.stringList("incomingCapabilities"),
                outgoingCapabilities = packet.stringList("outgoingCapabilities"),
            )
        }
    }
}
