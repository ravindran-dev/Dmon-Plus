// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.IBinder
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import org.dmon.plus.DmonPlusApp
import org.dmon.plus.MainActivity
import org.dmon.plus.R

class LinkService : Service() {
    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private lateinit var engine: DmonEngine
    private var connectivityManager: ConnectivityManager? = null
    private var callbackRegistered = false

    private val networkCallback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            engine.onNetworkChanged()
        }

        override fun onLinkPropertiesChanged(network: Network, linkProperties: android.net.LinkProperties) {
            engine.onNetworkChanged()
        }
    }

    override fun onCreate() {
        super.onCreate()
        engine = (application as DmonPlusApp).engine
        startForeground(NOTIFICATION_ID, buildNotification("Waiting for Wi-Fi…"))
        engine.start()

        connectivityManager = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .addTransportType(NetworkCapabilities.TRANSPORT_ETHERNET)
            .build()
        runCatching {
            connectivityManager?.registerNetworkCallback(request, networkCallback)
            callbackRegistered = true
        }

        serviceScope.launch {
            engine.state.collectLatest { state ->
                val online = state.peers.filter { it.online && it.paired }
                val text = if (online.isEmpty()) {
                    "Ready on Wi-Fi"
                } else {
                    "Connected to ${online.joinToString(", ") { it.name }}"
                }
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                nm.notify(NOTIFICATION_ID, buildNotification(text))
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        engine.discoverNow()
        return START_STICKY
    }

    override fun onDestroy() {
        if (callbackRegistered) {
            runCatching { connectivityManager?.unregisterNetworkCallback(networkCallback) }
        }
        serviceScope.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun buildNotification(text: String) = NotificationCompat.Builder(this, DmonEngine.CHANNEL_SERVICE)
        .setSmallIcon(R.drawable.dmon_plus_foreground)
        .setContentTitle("Dmon Plus")
        .setContentText(text)
        .setOngoing(true)
        .setContentIntent(
            PendingIntent.getActivity(
                this,
                0,
                Intent(this, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE,
            ),
        )
        .build()

    companion object {
        private const val NOTIFICATION_ID = 1716

        fun start(context: Context) {
            context.startForegroundService(Intent(context, LinkService::class.java))
        }
    }
}
