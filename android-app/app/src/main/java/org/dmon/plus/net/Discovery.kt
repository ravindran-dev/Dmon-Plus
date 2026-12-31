// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import org.dmon.plus.protocol.DeviceIdentity
import org.dmon.plus.protocol.Packet
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket

class Discovery(
    context: Context,
    private val scope: CoroutineScope,
    private val localIdentity: (tcpPort: Int) -> DeviceIdentity,
    private val targetHosts: () -> List<String>,
    private val onUdpIdentity: (identity: DeviceIdentity, sender: InetAddress) -> Unit,
    private val onTcpAccepted: (socket: Socket) -> Unit,
) {
    private val nsdManager = context.getSystemService(Context.NSD_SERVICE) as? NsdManager
    private val multicastLock = (context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager)
        ?.createMulticastLock("dmonPlusMdns")
        ?.apply { setReferenceCounted(false) }

    @Volatile
    private var running = false
    private var serverSocket: ServerSocket? = null
    private var udpSocket: DatagramSocket? = null
    private var tcpJob: Job? = null
    private var udpJob: Job? = null
    private var registrationListener: NsdManager.RegistrationListener? = null
    private var discoveryListener: NsdManager.DiscoveryListener? = null

    val tcpPort: Int
        get() = serverSocket?.localPort ?: DEFAULT_PORT

    fun start() {
        if (running) return
        running = true
        startTcpServer()
        startUdpListener()
        startMdns()
        broadcast()
    }

    fun stop() {
        running = false
        stopMdns()
        runCatching { serverSocket?.close() }
        runCatching { udpSocket?.close() }
        serverSocket = null
        udpSocket = null
        tcpJob?.cancel()
        udpJob?.cancel()
        tcpJob = null
        udpJob = null
    }

    fun restartMdns() {
        if (!running) return
        stopMdns()
        startMdns()
    }

    fun broadcast(extraHosts: List<String> = emptyList()) {
        val port = serverSocket?.localPort ?: return
        scope.launch(Dispatchers.IO) {
            val payload = localIdentity(port).toPacket().serialize().toByteArray(Charsets.UTF_8)
            val targets = linkedSetOf<InetAddress>()
            runCatching { targets.add(InetAddress.getByName("255.255.255.255")) }
            targets.addAll(subnetBroadcastAddresses())
            for (host in targetHosts() + extraHosts) {
                runCatching { targets.add(InetAddress.getByName(host)) }
            }
            DatagramSocket().use { socket ->
                runCatching { socket.reuseAddress = true }
                runCatching { socket.broadcast = true }
                for (target in targets) {
                    runCatching {
                        socket.send(DatagramPacket(payload, payload.size, target, DEFAULT_PORT))
                    }.onFailure {
                        Log.d(TAG, "UDP send to $target failed: ${it.message}")
                    }
                }
            }
        }
    }

    fun sendUdpTo(address: InetAddress) {
        val port = serverSocket?.localPort ?: return
        scope.launch(Dispatchers.IO) {
            val payload = localIdentity(port).toPacket().serialize().toByteArray(Charsets.UTF_8)
            runCatching {
                DatagramSocket().use { socket ->
                    socket.send(DatagramPacket(payload, payload.size, address, DEFAULT_PORT))
                }
            }
        }
    }

    private fun startTcpServer() {
        var server: ServerSocket? = null
        for (port in DEFAULT_PORT..MAX_PORT) {
            server = runCatching {
                ServerSocket().apply {
                    reuseAddress = true
                    bind(InetSocketAddress(port))
                }
            }.getOrNull()
            if (server != null) break
        }
        if (server == null) {
            Log.e(TAG, "No free TCP port in $DEFAULT_PORT..$MAX_PORT")
            return
        }
        serverSocket = server
        tcpJob = scope.launch(Dispatchers.IO) {
            while (running) {
                val client = runCatching { server.accept() }.getOrNull() ?: break
                onTcpAccepted(client)
            }
        }
    }

    private fun startUdpListener() {
        val socket = runCatching {
            DatagramSocket(null).apply {
                reuseAddress = true
                broadcast = true
                bind(InetSocketAddress(DEFAULT_PORT))
            }
        }.onFailure {
            Log.w(TAG, "Could not bind UDP $DEFAULT_PORT: ${it.message}")
        }.getOrNull() ?: return

        udpSocket = socket
        udpJob = scope.launch(Dispatchers.IO) {
            val buf = ByteArray(16 * 1024)
            while (running) {
                val packet = DatagramPacket(buf, buf.size)
                val ok = runCatching { socket.receive(packet) }.isSuccess
                if (!ok) break
                val line = String(packet.data, packet.offset, packet.length, Charsets.UTF_8).trim()
                val parsed = Packet.parse(line) ?: continue
                val identity = DeviceIdentity.fromPacket(parsed) ?: continue
                onUdpIdentity(identity, packet.address)
            }
        }
    }

    private fun startMdns() {
        val manager = nsdManager ?: return
        val local = localIdentity(tcpPort)
        runCatching { multicastLock?.acquire() }

        if (registrationListener == null) {
            val info = NsdServiceInfo().apply {
                serviceName = local.deviceId
                serviceType = SERVICE_TYPE
                port = local.tcpPort
                setAttribute("id", local.deviceId)
                setAttribute("name", local.deviceName)
                setAttribute("type", local.deviceType)
                setAttribute("protocol", Packet.PROTOCOL_VERSION.toString())
            }
            val reg = object : NsdManager.RegistrationListener {
                override fun onServiceRegistered(serviceInfo: NsdServiceInfo) = Unit
                override fun onRegistrationFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {
                    Log.w(TAG, "mDNS register failed: $errorCode")
                }
                override fun onServiceUnregistered(serviceInfo: NsdServiceInfo) = Unit
                override fun onUnregistrationFailed(serviceInfo: NsdServiceInfo, errorCode: Int) = Unit
            }
            registrationListener = reg
            runCatching { manager.registerService(info, NsdManager.PROTOCOL_DNS_SD, reg) }
                .onFailure { registrationListener = null }
        }

        if (discoveryListener == null) {
            val disc = object : NsdManager.DiscoveryListener {
                override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {
                    Log.w(TAG, "mDNS discovery start failed: $errorCode")
                    discoveryListener = null
                }
                override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) = Unit
                override fun onDiscoveryStarted(serviceType: String) = Unit
                override fun onDiscoveryStopped(serviceType: String) = Unit
                override fun onServiceLost(serviceInfo: NsdServiceInfo) = Unit
                override fun onServiceFound(serviceInfo: NsdServiceInfo) {
                    if (serviceInfo.serviceName == local.deviceId) return
                    runCatching {
                        manager.resolveService(
                            serviceInfo,
                            object : NsdManager.ResolveListener {
                                override fun onResolveFailed(info: NsdServiceInfo, errorCode: Int) = Unit
                                override fun onServiceResolved(info: NsdServiceInfo) {
                                    val host = info.host ?: return
                                    sendUdpTo(host)
                                }
                            },
                        )
                    }
                }
            }
            discoveryListener = disc
            runCatching { manager.discoverServices(SERVICE_TYPE, NsdManager.PROTOCOL_DNS_SD, disc) }
                .onFailure { discoveryListener = null }
        }
    }

    private fun stopMdns() {
        val manager = nsdManager ?: return
        registrationListener?.let {
            runCatching { manager.unregisterService(it) }
        }
        discoveryListener?.let {
            runCatching { manager.stopServiceDiscovery(it) }
        }
        registrationListener = null
        discoveryListener = null
        runCatching {
            if (multicastLock?.isHeld == true) multicastLock.release()
        }
    }

    private fun subnetBroadcastAddresses(): List<InetAddress> {
        val result = mutableListOf<InetAddress>()
        runCatching {
            val interfaces = NetworkInterface.getNetworkInterfaces() ?: return result
            while (interfaces.hasMoreElements()) {
                val iface = interfaces.nextElement()
                if (!iface.isUp || iface.isLoopback) continue
                for (addr in iface.interfaceAddresses) {
                    val ip = addr.address
                    val bcast = addr.broadcast
                    if (ip is Inet4Address && bcast != null) {
                        result.add(bcast)
                    }
                }
            }
        }
        return result
    }

    companion object {
        private const val TAG = "DmonDiscovery"
        private const val SERVICE_TYPE = "_kdeconnect._udp."
        const val DEFAULT_PORT = 1716
        const val MAX_PORT = 1764
    }
}
