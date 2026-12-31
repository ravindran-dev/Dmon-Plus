// SPDX-License-Identifier: MIT
package org.dmon.plus

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.core.content.ContextCompat
import org.dmon.plus.net.LinkService
import org.dmon.plus.ui.DmonPlusTheme
import org.dmon.plus.ui.HomeScreen

class MainActivity : ComponentActivity() {
    private var pendingFilePeerId: String? = null

    private val pickFile = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        val peerId = pendingFilePeerId
        pendingFilePeerId = null
        if (uri != null && peerId != null) {
            (application as DmonPlusApp).engine.sendFile(peerId, uri)
        }
    }

    private val requestNotifications = registerForActivityResult(ActivityResultContracts.RequestPermission()) { _ -> }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestNotifications.launch(Manifest.permission.POST_NOTIFICATIONS)
        }

        LinkService.start(this)
        handleShareIntent(intent)

        val engine = (application as DmonPlusApp).engine
        setContent {
            val state by engine.state.collectAsState()
            DmonPlusTheme(state.theme) {
                HomeScreen(
                    state = state,
                    onDiscover = engine::discoverNow,
                    onAddHost = engine::connectToHost,
                    onPair = engine::requestPair,
                    onAccept = engine::acceptPair,
                    onReject = engine::rejectPair,
                    onUnpair = engine::unpair,
                    onPing = engine::ping,
                    onSendClipboard = { id -> engine.sendClipboard(id) },
                    onSendLink = engine::sendLink,
                    onPickFile = { id ->
                        pendingFilePeerId = id
                        pickFile.launch(arrayOf("*/*"))
                    },
                )
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleShareIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND) return
        val engine = (application as DmonPlusApp).engine
        val target = engine.state.value.peers.firstOrNull { it.online && it.paired } ?: return
        val stream = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)
        if (stream != null) {
            engine.sendFile(target.id, stream)
        } else if (!text.isNullOrBlank()) {
            if (text.startsWith("http://") || text.startsWith("https://")) {
                engine.sendLink(target.id, text)
            } else {
                engine.sendClipboard(target.id, text)
            }
        }
    }
}
