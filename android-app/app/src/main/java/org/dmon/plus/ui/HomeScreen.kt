// SPDX-License-Identifier: MIT
package org.dmon.plus.ui

import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.dmon.plus.net.EngineUiState
import org.dmon.plus.net.PeerUiState

@Composable
fun HomeScreen(
    state: EngineUiState,
    onDiscover: () -> Unit,
    onAddHost: (String) -> Unit,
    onPair: (String) -> Unit,
    onAccept: (String) -> Unit,
    onReject: (String) -> Unit,
    onUnpair: (String) -> Unit,
    onPing: (String) -> Unit,
    onSendClipboard: (String) -> Unit,
    onSendLink: (String, String) -> Unit,
    onPickFile: (String) -> Unit,
) {
    var hostInput by remember { mutableStateOf("") }
    var linkTarget by remember { mutableStateOf<String?>(null) }
    var linkInput by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            .statusBarsPadding()
            .padding(horizontal = 18.dp, vertical = 14.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Column {
                Text(
                    text = "DMON PLUS",
                    color = MaterialTheme.colorScheme.primary,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Monospace,
                    letterSpacing = 1.6.sp,
                )
                Text(
                    text = if (state.running) "Active on Wi-Fi · ${state.deviceName}" else "Starting…",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    fontSize = 12.sp,
                )
            }
            OutlinedButton(onClick = onDiscover, shape = RoundedCornerShape(10.dp)) {
                Text("Refresh", fontSize = 12.sp)
            }
        }

        Spacer(Modifier.height(14.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            OutlinedTextField(
                value = hostInput,
                onValueChange = { hostInput = it },
                placeholder = { Text("PC IP (e.g. 192.168.137.132)", fontSize = 13.sp) },
                singleLine = true,
                modifier = Modifier.weight(1f),
                shape = RoundedCornerShape(12.dp),
            )
            Spacer(Modifier.width(8.dp))
            Button(
                onClick = {
                    onAddHost(hostInput)
                    hostInput = ""
                },
                enabled = hostInput.isNotBlank(),
                shape = RoundedCornerShape(12.dp),
            ) {
                Text("Connect")
            }
        }

        Spacer(Modifier.height(16.dp))

        LazyColumn(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (state.peers.isEmpty()) {
                item {
                    Surface(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(16.dp),
                        color = MaterialTheme.colorScheme.surface,
                    ) {
                        Column(Modifier.padding(18.dp)) {
                            Text("Searching for your desktop…", fontWeight = FontWeight.SemiBold)
                            Spacer(Modifier.height(4.dp))
                            Text(
                                "Make sure Dmon Plus is running on the same Wi-Fi, or enter the PC's IP above.",
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                fontSize = 13.sp,
                            )
                        }
                    }
                }
            }

            items(state.peers, key = { it.id }) { peer ->
                PeerCard(
                    peer = peer,
                    showLinkInput = linkTarget == peer.id,
                    linkInput = linkInput,
                    onLinkInputChange = { linkInput = it },
                    onToggleLink = {
                        linkTarget = if (linkTarget == peer.id) null else peer.id
                    },
                    onSendLink = {
                        onSendLink(peer.id, linkInput)
                        linkInput = ""
                        linkTarget = null
                    },
                    onPair = { onPair(peer.id) },
                    onAccept = { onAccept(peer.id) },
                    onReject = { onReject(peer.id) },
                    onUnpair = { onUnpair(peer.id) },
                    onPing = { onPing(peer.id) },
                    onSendClipboard = { onSendClipboard(peer.id) },
                    onPickFile = { onPickFile(peer.id) },
                )
            }

            if (state.events.isNotEmpty()) {
                item {
                    Spacer(Modifier.height(8.dp))
                    Text(
                        text = "ACTIVITY",
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        fontSize = 11.sp,
                        fontFamily = FontFamily.Monospace,
                        letterSpacing = 1.2.sp,
                    )
                }
                items(state.events.take(8)) { event ->
                    Text(
                        text = "• $event",
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        fontSize = 12.sp,
                    )
                }
            }
        }
    }
}

@Composable
private fun PeerCard(
    peer: PeerUiState,
    showLinkInput: Boolean,
    linkInput: String,
    onLinkInputChange: (String) -> Unit,
    onToggleLink: () -> Unit,
    onSendLink: () -> Unit,
    onPair: () -> Unit,
    onAccept: () -> Unit,
    onReject: () -> Unit,
    onUnpair: () -> Unit,
    onPing: () -> Unit,
    onSendClipboard: () -> Unit,
    onPickFile: () -> Unit,
) {
    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(16.dp),
        color = MaterialTheme.colorScheme.surface,
    ) {
        Column(Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(10.dp)
                        .clip(CircleShape)
                        .background(if (peer.online) MaterialTheme.colorScheme.primary else Color(0xFF555E6B)),
                )
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text(peer.name, fontWeight = FontWeight.SemiBold, fontSize = 16.sp)
                    val status = buildString {
                        append(if (peer.online) "Online" else "Offline")
                        append(" · ")
                        append(if (peer.paired) "Paired" else "Not paired")
                        if (!peer.host.isNullOrBlank()) append(" · ${peer.host}")
                    }
                    Text(status, color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 12.sp)
                }
                if (peer.paired) {
                    TextButton(onClick = onUnpair) {
                        Text("Unpair", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }

            Spacer(Modifier.height(12.dp))

            if (!peer.paired) {
                if (!peer.verificationKey.isNullOrBlank() && (peer.pairRequestedByMe || peer.pairRequestedByPeer)) {
                    Text(
                        text = "Verification code: ${peer.verificationKey}",
                        fontFamily = FontFamily.Monospace,
                        color = MaterialTheme.colorScheme.primary,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(8.dp))
                }
                if (peer.pairRequestedByPeer) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(onClick = onAccept, modifier = Modifier.weight(1f)) { Text("Accept") }
                        OutlinedButton(onClick = onReject, modifier = Modifier.weight(1f)) { Text("Reject") }
                    }
                } else if (peer.pairRequestedByMe) {
                    OutlinedButton(onClick = onReject, modifier = Modifier.fillMaxWidth()) { Text("Cancel request") }
                } else {
                    Button(onClick = onPair, modifier = Modifier.fillMaxWidth()) { Text("Pair") }
                }
            } else if (peer.online) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = onPickFile,
                        modifier = Modifier.weight(1f),
                        colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.primary),
                    ) { Text("Send file") }
                    OutlinedButton(onClick = onPing, modifier = Modifier.weight(1f)) { Text("Ping") }
                }
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = onSendClipboard, modifier = Modifier.weight(1f)) { Text("Clipboard") }
                    OutlinedButton(onClick = onToggleLink, modifier = Modifier.weight(1f)) { Text("Send link") }
                }
                if (showLinkInput) {
                    Spacer(Modifier.height(10.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(
                            value = linkInput,
                            onValueChange = onLinkInputChange,
                            placeholder = { Text("https://…", fontSize = 13.sp) },
                            singleLine = true,
                            modifier = Modifier.weight(1f),
                        )
                        Spacer(Modifier.width(8.dp))
                        Button(onClick = onSendLink, enabled = linkInput.isNotBlank()) { Text("Send") }
                    }
                }
            }
        }
    }
}
