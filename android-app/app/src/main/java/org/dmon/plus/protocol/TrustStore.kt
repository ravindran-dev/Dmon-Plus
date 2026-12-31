// SPDX-License-Identifier: MIT
package org.dmon.plus.protocol

import android.content.Context
import org.json.JSONObject
import java.security.cert.X509Certificate

data class TrustedPeer(
    val id: String,
    val name: String,
    val type: String,
    val certificate: X509Certificate,
    val lastHost: String? = null,
    val lastPort: Int = 1716,
)

class TrustStore(context: Context) {
    private val prefs = context.getSharedPreferences("dmon_plus_trusted", Context.MODE_PRIVATE)

    @Synchronized
    fun get(deviceId: String): TrustedPeer? {
        val raw = prefs.getString(deviceId, null) ?: return null
        return runCatching {
            val obj = JSONObject(raw)
            val cert = CryptoStore.decodeCertificate(obj.getString("cert")) ?: return null
            TrustedPeer(
                id = deviceId,
                name = obj.optString("name", deviceId),
                type = obj.optString("type", "desktop"),
                certificate = cert,
                lastHost = obj.optString("host").takeIf { it.isNotBlank() },
                lastPort = obj.optInt("port", 1716),
            )
        }.getOrNull()
    }

    @Synchronized
    fun all(): List<TrustedPeer> = prefs.all.keys.mapNotNull { get(it) }

    @Synchronized
    fun save(peer: TrustedPeer) {
        val obj = JSONObject()
            .put("name", peer.name)
            .put("type", peer.type)
            .put("cert", CryptoStore.encodeCertificate(peer.certificate))
            .put("host", peer.lastHost ?: "")
            .put("port", peer.lastPort)
        prefs.edit().putString(peer.id, obj.toString()).apply()
    }

    @Synchronized
    fun updateAddress(deviceId: String, host: String, port: Int) {
        val current = get(deviceId) ?: return
        if (current.lastHost == host && current.lastPort == port) return
        save(current.copy(lastHost = host, lastPort = port))
    }

    @Synchronized
    fun remove(deviceId: String) {
        prefs.edit().remove(deviceId).apply()
    }

    @Synchronized
    fun isTrusted(deviceId: String): Boolean = prefs.contains(deviceId)

    @Synchronized
    fun customHosts(): List<String> =
        prefs.getString(CUSTOM_HOSTS_KEY, "")
            .orEmpty()
            .split(",")
            .map { it.trim() }
            .filter { it.isNotEmpty() }

    @Synchronized
    fun addCustomHost(host: String) {
        val trimmed = host.trim()
        if (trimmed.isEmpty()) return
        val updated = (customHosts() + trimmed).distinct()
        prefs.edit().putString(CUSTOM_HOSTS_KEY, updated.joinToString(",")).apply()
    }

    @Synchronized
    fun removeCustomHost(host: String) {
        val updated = customHosts().filterNot { it == host }
        prefs.edit().putString(CUSTOM_HOSTS_KEY, updated.joinToString(",")).apply()
    }

    companion object {
        private const val CUSTOM_HOSTS_KEY = "__custom_hosts__"
    }
}
