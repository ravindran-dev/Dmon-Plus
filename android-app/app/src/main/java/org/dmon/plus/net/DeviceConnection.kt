// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.launch
import org.dmon.plus.protocol.CryptoStore
import org.dmon.plus.protocol.DeviceIdentity
import org.dmon.plus.protocol.Packet
import org.dmon.plus.protocol.TrustStore
import org.json.JSONObject
import java.io.BufferedReader
import java.io.BufferedWriter
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.security.cert.X509Certificate
import javax.net.ssl.SSLServerSocket
import javax.net.ssl.SSLSocket

class DeviceConnection(
    private val context: Context,
    private val scope: CoroutineScope,
    private val crypto: CryptoStore,
    private val trustStore: TrustStore,
    private val localIdentity: () -> DeviceIdentity,
    val peerIdentity: DeviceIdentity,
    val remoteAddress: InetAddress,
    private val sslSocket: SSLSocket,
    val peerCertificate: X509Certificate,
    private val onPacket: (DeviceConnection, Packet) -> Unit,
    private val onClosed: (DeviceConnection) -> Unit,
    private val onLog: (String) -> Unit,
    private val onTransfer: (name: String, sizeBytes: Long, direction: String, deviceName: String, uri: String?) -> Unit = { _, _, _, _, _ -> },
) {
    private val writer = BufferedWriter(OutputStreamWriter(sslSocket.outputStream, Charsets.UTF_8))
    private val reader = BufferedReader(InputStreamReader(sslSocket.inputStream, Charsets.UTF_8))
    private val sendQueue = Channel<Packet>(capacity = Channel.UNLIMITED)
    private var readJob: Job? = null
    private var writeJob: Job? = null

    @Volatile
    var isClosed = false
        private set

    fun start() {
        writeJob = scope.launch(Dispatchers.IO) {
            try {
                for (packet in sendQueue) {
                    if (isClosed) break
                    writer.write(packet.serialize())
                    writer.flush()
                }
            } catch (e: kotlinx.coroutines.CancellationException) {
                // Normal shutdown/replace.
            } catch (e: Exception) {
                if (!isClosed) {
                    Log.w("DmonConn", "Send failed for ${peerIdentity.deviceName}: ${e.message}")
                }
                close()
            }
        }
        readJob = scope.launch(Dispatchers.IO) {
            try {
                while (!isClosed) {
                    val line = reader.readLine() ?: break
                    if (line.isBlank()) continue
                    val packet = Packet.parse(line) ?: continue
                    onPacket(this@DeviceConnection, packet)
                }
            } catch (e: Exception) {
                Log.d("DmonConn", "Read ended for ${peerIdentity.deviceName}: ${e.message}")
            } finally {
                close()
            }
        }
    }

    fun send(packet: Packet): Boolean {
        if (isClosed) return false
        return sendQueue.trySend(packet).isSuccess
    }

    fun sendFile(uri: Uri) {
        scope.launch(Dispatchers.IO) {
            val resolver = context.contentResolver
            var name = "file"
            var size = -1L
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (nameIdx >= 0 && !cursor.isNull(nameIdx)) name = cursor.getString(nameIdx)
                    if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) size = cursor.getLong(sizeIdx)
                }
            }

            val expectedCert = trustStore.get(peerIdentity.deviceId)?.certificate ?: peerCertificate
            val sslCtx = crypto.createSslContext(expectedCert)
            var payloadServer: SSLServerSocket? = null
            var chosenPort = -1
            for (port in 1739..1764) {
                val created = runCatching {
                    (sslCtx.serverSocketFactory.createServerSocket(port) as SSLServerSocket).apply {
                        reuseAddress = true
                        needClientAuth = true
                        soTimeout = 15_000
                    }
                }.getOrNull()
                if (created != null) {
                    payloadServer = created
                    chosenPort = port
                    break
                }
            }
            if (payloadServer == null) {
                onLog("Could not open transfer port for $name")
                return@launch
            }

            val transferPacket = Packet(
                type = Packet.TYPE_SHARE_REQUEST,
                body = JSONObject().put("filename", name),
                payloadSize = if (size >= 0) size else null,
                payloadTransferInfo = JSONObject().put("port", chosenPort),
            )
            if (!send(transferPacket)) {
                runCatching { payloadServer.close() }
                return@launch
            }

            runCatching {
                payloadServer.use { server ->
                    (server.accept() as SSLSocket).use { client ->
                        client.startHandshake()
                        resolver.openInputStream(uri)?.use { input ->
                            client.outputStream.use { output ->
                                input.copyTo(output, bufferSize = 64 * 1024)
                                output.flush()
                            }
                        }
                    }
                }
                onLog("Sent $name to ${peerIdentity.deviceName}")
                onTransfer(name, size.coerceAtLeast(0L), "sent", peerIdentity.deviceName, uri.toString())
            }.onFailure {
                onLog("Failed to send $name: ${it.message}")
            }
        }
    }

    fun receiveFile(packet: Packet) {
        val port = packet.payloadTransferInfo?.optInt("port", -1) ?: -1
        val filename = packet.stringOrNull("filename")?.substringAfterLast('/')?.ifBlank { "dmon-file" } ?: "dmon-file"
        if (port !in 1..65535) return
        scope.launch(Dispatchers.IO) {
            runCatching {
                val expectedCert = trustStore.get(peerIdentity.deviceId)?.certificate ?: peerCertificate
                val sslCtx = crypto.createSslContext(expectedCert)
                (sslCtx.socketFactory.createSocket() as SSLSocket).use { socket ->
                    socket.connect(InetSocketAddress(remoteAddress, port), 10_000)
                    socket.soTimeout = 30_000
                    socket.startHandshake()
                    val resolver = context.contentResolver
                    val values = ContentValues().apply {
                        put(MediaStore.Downloads.DISPLAY_NAME, filename)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/Dmon Plus")
                        }
                    }
                    val targetUri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                        ?: error("Unable to create file in Downloads")
                    var copied = 0L
                    resolver.openOutputStream(targetUri)?.use { out ->
                        copied = socket.inputStream.copyTo(out, bufferSize = 64 * 1024)
                        out.flush()
                    }
                    onTransfer(filename, copied, "received", peerIdentity.deviceName, targetUri.toString())
                }
                onLog("Received $filename from ${peerIdentity.deviceName}")
            }.onFailure {
                onLog("Failed to receive $filename: ${it.message}")
            }
        }
    }

    fun close() {
        if (isClosed) return
        isClosed = true
        sendQueue.close()
        writeJob?.cancel()
        readJob?.cancel()
        runCatching { sslSocket.close() }
        onClosed(this)
    }

    companion object {
        fun fromIncomingTcp(
            rawSocket: Socket,
            context: Context,
            scope: CoroutineScope,
            crypto: CryptoStore,
            trustStore: TrustStore,
            localIdentity: () -> DeviceIdentity,
            onPacket: (DeviceConnection, Packet) -> Unit,
            onClosed: (DeviceConnection) -> Unit,
            onLog: (String) -> Unit,
            onTransfer: (name: String, sizeBytes: Long, direction: String, deviceName: String, uri: String?) -> Unit = { _, _, _, _, _ -> },
        ): DeviceConnection? {
            return runCatching {
                rawSocket.keepAlive = true
                rawSocket.tcpNoDelay = true
                rawSocket.soTimeout = 10_000
                val reader = BufferedReader(InputStreamReader(rawSocket.inputStream, Charsets.UTF_8))
                val line = reader.readLine() ?: error("Empty identity")
                val initialIdentity = DeviceIdentity.fromPacket(Packet.parse(line) ?: error("Invalid identity"))
                    ?: error("Bad identity packet")
                if (initialIdentity.deviceId == crypto.deviceId) {
                    rawSocket.close()
                    return null
                }

                val trusted = trustStore.get(initialIdentity.deviceId)
                val sslCtx = crypto.createSslContext(trusted?.certificate)
                // Protocol v8: TCP acceptor acts as TLS CLIENT.
                val sslSocket = sslCtx.socketFactory.createSocket(
                    rawSocket,
                    rawSocket.inetAddress.hostAddress,
                    rawSocket.port,
                    true,
                ) as SSLSocket
                crypto.configurePeerAuth(sslSocket, isServer = false, paired = trusted != null)
                sslSocket.startHandshake()
                sslSocket.soTimeout = 0

                val peerCert = sslSocket.session.peerCertificates.firstOrNull() as? X509Certificate
                    ?: error("No peer certificate")
                val finalIdentity = exchangeSecureIdentity(sslSocket, localIdentity()) ?: initialIdentity

                DeviceConnection(
                    context = context,
                    scope = scope,
                    crypto = crypto,
                    trustStore = trustStore,
                    localIdentity = localIdentity,
                    peerIdentity = finalIdentity,
                    remoteAddress = rawSocket.inetAddress,
                    sslSocket = sslSocket,
                    peerCertificate = peerCert,
                    onPacket = onPacket,
                    onClosed = onClosed,
                    onLog = onLog,
                    onTransfer = onTransfer,
                )
            }.getOrElse {
                runCatching { rawSocket.close() }
                null
            }
        }

        fun fromOutgoingTcp(
            address: InetAddress,
            peerIdentity: DeviceIdentity,
            context: Context,
            scope: CoroutineScope,
            crypto: CryptoStore,
            trustStore: TrustStore,
            localIdentity: () -> DeviceIdentity,
            onPacket: (DeviceConnection, Packet) -> Unit,
            onClosed: (DeviceConnection) -> Unit,
            onLog: (String) -> Unit,
            onTransfer: (name: String, sizeBytes: Long, direction: String, deviceName: String, uri: String?) -> Unit = { _, _, _, _, _ -> },
        ): DeviceConnection? {
            return runCatching {
                val rawSocket = Socket()
                rawSocket.keepAlive = true
                rawSocket.tcpNoDelay = true
                rawSocket.connect(InetSocketAddress(address, peerIdentity.tcpPort), 4_000)
                rawSocket.soTimeout = 10_000

                val writer = BufferedWriter(OutputStreamWriter(rawSocket.outputStream, Charsets.UTF_8))
                writer.write(localIdentity().toPacket().serialize())
                writer.flush()

                val trusted = trustStore.get(peerIdentity.deviceId)
                val sslCtx = crypto.createSslContext(trusted?.certificate)
                // Protocol v8: TCP connector acts as TLS SERVER.
                val sslSocket = sslCtx.socketFactory.createSocket(
                    rawSocket,
                    address.hostAddress,
                    peerIdentity.tcpPort,
                    true,
                ) as SSLSocket
                crypto.configurePeerAuth(sslSocket, isServer = true, paired = trusted != null)
                sslSocket.startHandshake()
                sslSocket.soTimeout = 0

                val peerCert = sslSocket.session.peerCertificates.firstOrNull() as? X509Certificate
                    ?: error("No peer certificate")
                val finalIdentity = exchangeSecureIdentity(sslSocket, localIdentity()) ?: peerIdentity

                DeviceConnection(
                    context = context,
                    scope = scope,
                    crypto = crypto,
                    trustStore = trustStore,
                    localIdentity = localIdentity,
                    peerIdentity = finalIdentity,
                    remoteAddress = address,
                    sslSocket = sslSocket,
                    peerCertificate = peerCert,
                    onPacket = onPacket,
                    onClosed = onClosed,
                    onLog = onLog,
                    onTransfer = onTransfer,
                )
            }.getOrNull()
        }

        private fun exchangeSecureIdentity(sslSocket: SSLSocket, local: DeviceIdentity): DeviceIdentity? {
            val out = BufferedWriter(OutputStreamWriter(sslSocket.outputStream, Charsets.UTF_8))
            out.write(local.toPacket().serialize())
            out.flush()
            val reader = BufferedReader(InputStreamReader(sslSocket.inputStream, Charsets.UTF_8))
            val line = reader.readLine() ?: return null
            val packet = Packet.parse(line) ?: return null
            return DeviceIdentity.fromPacket(packet)
        }
    }
}
