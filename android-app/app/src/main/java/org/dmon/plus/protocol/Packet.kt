// SPDX-License-Identifier: MIT
package org.dmon.plus.protocol

import org.json.JSONArray
import org.json.JSONObject

data class Packet(
    val type: String,
    val body: JSONObject = JSONObject(),
    val id: Long = System.currentTimeMillis(),
    val payloadSize: Long? = null,
    val payloadTransferInfo: JSONObject? = null,
) {
    fun serialize(): String {
        val root = JSONObject()
        root.put("id", id)
        root.put("type", type)
        root.put("body", body)
        if (payloadSize != null && payloadSize >= 0) {
            root.put("payloadSize", payloadSize)
        }
        if (payloadTransferInfo != null) {
            root.put("payloadTransferInfo", payloadTransferInfo)
        }
        return root.toString() + "\n"
    }

    fun stringOrNull(key: String): String? =
        if (body.has(key) && !body.isNull(key)) body.optString(key) else null

    fun stringList(key: String): List<String> {
        val arr: JSONArray = body.optJSONArray(key) ?: return emptyList()
        return buildList(arr.length()) {
            for (i in 0 until arr.length()) {
                val item = arr.optString(i)
                if (item.isNotEmpty()) add(item)
            }
        }
    }

    companion object {
        const val PROTOCOL_VERSION = 8

        const val TYPE_IDENTITY = "kdeconnect.identity"
        const val TYPE_PAIR = "kdeconnect.pair"
        const val TYPE_PING = "kdeconnect.ping"
        const val TYPE_BATTERY = "kdeconnect.battery"
        const val TYPE_BATTERY_REQUEST = "kdeconnect.battery.request"
        const val TYPE_CLIPBOARD = "kdeconnect.clipboard"
        const val TYPE_CLIPBOARD_CONNECT = "kdeconnect.clipboard.connect"
        const val TYPE_SHARE_REQUEST = "kdeconnect.share.request"
        const val TYPE_FIND_PHONE = "kdeconnect.findmyphone.request"
        const val TYPE_NOTIFICATION = "kdeconnect.notification"
        const val TYPE_NOTIFICATION_REQUEST = "kdeconnect.notification.request"
        const val TYPE_MPRIS = "kdeconnect.mpris"
        const val TYPE_MPRIS_REQUEST = "kdeconnect.mpris.request"
        const val TYPE_SYSTEMVOLUME = "kdeconnect.systemvolume"
        const val TYPE_SYSTEMVOLUME_REQUEST = "kdeconnect.systemvolume.request"
        const val TYPE_DMON_THEME = "dmon.theme"

        fun parse(line: String): Packet? {
            return runCatching {
                val root = JSONObject(line)
                val type = root.optString("type")
                if (type.isBlank()) return null
                Packet(
                    type = type,
                    body = root.optJSONObject("body") ?: JSONObject(),
                    id = root.optLong("id", System.currentTimeMillis()),
                    payloadSize = if (root.has("payloadSize")) root.optLong("payloadSize") else null,
                    payloadTransferInfo = root.optJSONObject("payloadTransferInfo"),
                )
            }.getOrNull()
        }
    }
}
