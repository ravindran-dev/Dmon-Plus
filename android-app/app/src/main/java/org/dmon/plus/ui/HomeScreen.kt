// SPDX-License-Identifier: MIT
package org.dmon.plus.ui

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalDrawerSheet
import androidx.compose.material3.ModalNavigationDrawer
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.dmon.plus.R
import org.dmon.plus.net.AlertRecord
import org.dmon.plus.net.DmonThemeColors
import org.dmon.plus.net.EngineUiState
import org.dmon.plus.net.PeerUiState
import org.dmon.plus.net.TransferRecord
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private enum class NavTab { Devices, Transfers, Alerts, Settings }

@Composable
fun HomeScreen(
    state: EngineUiState,
    onDiscover: () -> Unit,
    onAddHost: (String) -> Unit,
    onRemoveHost: (String) -> Unit,
    onPair: (String) -> Unit,
    onAccept: (String) -> Unit,
    onReject: (String) -> Unit,
    onUnpair: (String) -> Unit,
    onPing: (String) -> Unit,
    onRing: (String) -> Unit,
    onSendClipboard: (String) -> Unit,
    onSendClipboardText: (String, String) -> Unit,
    onCopyClipboard: (String) -> Unit,
    onClearClipboard: () -> Unit,
    onSendLink: (String, String) -> Unit,
    onPickFile: (String) -> Unit,
    onOpenTransfer: (TransferRecord) -> Unit,
    onClearTransfers: () -> Unit,
    onMediaAction: (String, String) -> Unit,
    onRequestMedia: (String) -> Unit,
    onEncryptionInfo: (String) -> String,
    onSelectTheme: (DmonThemeColors) -> Unit,
    onToggleFollowPcTheme: (Boolean) -> Unit,
    onTogglePlugin: (String, Boolean) -> Unit,
    onSetDeviceName: (String) -> Unit,
    onSetDesktopVolume: (String, Int) -> Unit,
    onToggleDesktopMute: (String) -> Unit,
    onRequestDesktopVolume: (String) -> Unit,
    onCheckUpdates: () -> Unit,
    onInstallUpdate: () -> Unit,
    onOpenBatterySettings: () -> Unit,
    onOpenMediaAccess: () -> Unit,
) {
    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()
    var activeTab by remember { mutableStateOf(NavTab.Devices) }
    var selectedId by remember { mutableStateOf<String?>(null) }
    var showMenu by remember { mutableStateOf(false) }
    var showPairDialog by remember { mutableStateOf(false) }
    var showMediaDialog by remember { mutableStateOf(false) }
    var showClipboardDialog by remember { mutableStateOf(false) }
    var showPermissionsDialog by remember { mutableStateOf(false) }
    var showEncryptionDialog by remember { mutableStateOf(false) }
    var showAboutDialog by remember { mutableStateOf(false) }

    val activePeer = state.peers.firstOrNull { it.id == selectedId }
        ?: state.peers.firstOrNull { it.paired && it.online }
        ?: state.peers.firstOrNull { it.paired }
        ?: state.peers.firstOrNull()

    val cs = MaterialTheme.colorScheme
    val accent = cs.primary
    val onAccent = cs.onPrimary
    val bg = cs.background
    val bg1 = cs.surfaceContainerLow
    val surface = cs.surface
    val elevated = cs.surfaceVariant
    val border = cs.outline
    val fg = cs.onBackground
    val fg2 = cs.onSurfaceVariant

    ModalNavigationDrawer(
        drawerState = drawerState,
        drawerContent = {
            ModalDrawerSheet(
                modifier = Modifier.width(305.dp).fillMaxHeight(),
                drawerContainerColor = bg1,
                drawerContentColor = fg,
                drawerShape = RoundedCornerShape(topEnd = 26.dp, bottomEnd = 26.dp),
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .statusBarsPadding()
                        .navigationBarsPadding()
                        .padding(horizontal = 20.dp, vertical = 18.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Image(
                            painter = painterResource(R.drawable.dmon_plus_icon),
                            contentDescription = "Dmon Plus",
                            modifier = Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)),
                        )
                        Spacer(Modifier.width(12.dp))
                        Column {
                            Text("Dmon Plus", style = MaterialTheme.typography.titleMedium, fontSize = 18.sp, color = fg)
                            Text(state.deviceName, style = MaterialTheme.typography.bodySmall, color = fg2)
                        }
                    }

                    Spacer(Modifier.height(26.dp))
                    Text("Devices", style = MaterialTheme.typography.titleMedium, color = fg)
                    Spacer(Modifier.height(12.dp))

                    for (peer in state.peers) {
                        val isSelected = activePeer?.id == peer.id
                        val cardColor = if (isSelected) elevated else surface
                        Surface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(bottom = 10.dp)
                                .clickable {
                                    selectedId = peer.id
                                    activeTab = NavTab.Devices
                                    scope.launch { drawerState.close() }
                                },
                            shape = RoundedCornerShape(16.dp),
                            color = cardColor,
                            contentColor = fg,
                            border = BorderStroke(1.dp, if (isSelected) accent.copy(alpha = 0.45f) else border),
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                IconDevices(if (peer.online) accent else fg2, Modifier.size(22.dp), bgColor = cardColor)
                                Spacer(Modifier.width(14.dp))
                                Column(Modifier.weight(1f)) {
                                    Text(peer.name, style = MaterialTheme.typography.bodyMedium, color = fg, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    val statusText = when {
                                        peer.paired && peer.online -> "Connected"
                                        peer.paired -> "Offline"
                                        else -> "Ready to pair"
                                    }
                                    Text(
                                        statusText,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = if (peer.paired && peer.online) accent else fg2,
                                    )
                                }
                            }
                        }
                    }

                    OutlinedButton(
                        onClick = {
                            scope.launch { drawerState.close() }
                            onDiscover()
                            showPairDialog = true
                        },
                        modifier = Modifier.fillMaxWidth().height(50.dp),
                        shape = RoundedCornerShape(16.dp),
                        border = BorderStroke(1.3.dp, accent),
                    ) {
                        IconPlus(accent, Modifier.size(18.dp))
                        Spacer(Modifier.width(10.dp))
                        Text("Pair new device", color = fg, style = MaterialTheme.typography.bodyMedium)
                    }

                    Spacer(Modifier.height(22.dp))
                    Text("Theme · ${state.theme.name.removePrefix("Dmon ")}", style = MaterialTheme.typography.labelMedium, color = fg2)
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        for (t in DmonThemes.take(6)) {
                            val selected = t.name == state.theme.name
                            Box(
                                modifier = Modifier
                                    .size(32.dp)
                                    .clip(CircleShape)
                                    .background(Color(t.bg))
                                    .border(if (selected) 2.5.dp else 1.dp, if (selected) accent else Color(t.border), CircleShape)
                                    .clickable { onSelectTheme(t) },
                                contentAlignment = Alignment.Center,
                            ) {
                                Box(Modifier.size(12.dp).clip(CircleShape).background(Color(t.accent)))
                            }
                        }
                    }

                    Spacer(Modifier.weight(1f))
                    HorizontalDivider(color = border)
                    Spacer(Modifier.height(10.dp))

                    DrawerLink(
                        label = "Settings & Themes",
                        icon = { IconSettings(fg, Modifier.size(20.dp)) },
                        textColor = fg,
                        onClick = {
                            activeTab = NavTab.Settings
                            scope.launch { drawerState.close() }
                        },
                    )
                    DrawerLink(
                        label = "About",
                        icon = { IconInfo(fg, Modifier.size(20.dp)) },
                        textColor = fg,
                        onClick = {
                            scope.launch { drawerState.close() }
                            showAboutDialog = true
                        },
                    )
                }
            }
        },
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(bg)
                .background(
                    Brush.radialGradient(
                        colors = listOf(accent.copy(alpha = if (state.theme.isDark) 0.14f else 0.08f), Color.Transparent),
                        radius = 900f,
                    ),
                )
                .statusBarsPadding()
                .navigationBarsPadding(),
        ) {
            Column(modifier = Modifier.fillMaxSize()) {
                when (activeTab) {
                    NavTab.Devices -> DevicesTab(
                        state = state,
                        activePeer = activePeer,
                        showMenu = showMenu,
                        onOpenDrawer = { scope.launch { drawerState.open() } },
                        onToggleMenu = { showMenu = !showMenu },
                        onDismissMenu = { showMenu = false },
                        onOpenPairDialog = {
                            showMenu = false
                            onDiscover()
                            showPairDialog = true
                        },
                        onRing = { activePeer?.let { onRing(it.id) }; showMenu = false },
                        onPing = { activePeer?.let { onPing(it.id) }; showMenu = false },
                        onOpenPermissions = { showMenu = false; showPermissionsDialog = true },
                        onOpenEncryption = { showMenu = false; showEncryptionDialog = true },
                        onUnpair = { activePeer?.let { onUnpair(it.id) }; showMenu = false },
                        onPair = { activePeer?.let { onPair(it.id) } },
                        onAccept = { activePeer?.let { onAccept(it.id) } },
                        onReject = { activePeer?.let { onReject(it.id) } },
                        onPickFile = { activePeer?.let { onPickFile(it.id) } },
                        onClipboard = { showClipboardDialog = true },
                        onOpenMedia = {
                            activePeer?.let {
                                onRequestMedia(it.id)
                                onRequestDesktopVolume(it.id)
                            }
                            showMediaDialog = true
                        },
                        onOpenTransfer = onOpenTransfer,
                        onOpenMediaAccess = onOpenMediaAccess,
                    )

                    NavTab.Transfers -> TransfersTab(
                        deviceName = activePeer?.name ?: "All devices",
                        transfers = state.transfers,
                        onOpenDrawer = { scope.launch { drawerState.open() } },
                        onClear = onClearTransfers,
                        onOpenTransfer = onOpenTransfer,
                    )

                    NavTab.Alerts -> AlertsTab(
                        alerts = state.alerts,
                        onOpenDrawer = { scope.launch { drawerState.open() } },
                    )

                    NavTab.Settings -> SettingsTab(
                        state = state,
                        onOpenDrawer = { scope.launch { drawerState.open() } },
                        onDiscover = onDiscover,
                        onAddHost = onAddHost,
                        onRemoveHost = onRemoveHost,
                        onSelectTheme = onSelectTheme,
                        onToggleFollowPcTheme = onToggleFollowPcTheme,
                        onTogglePlugin = onTogglePlugin,
                        onSetDeviceName = onSetDeviceName,
                        onCheckUpdates = onCheckUpdates,
                        onInstallUpdate = onInstallUpdate,
                        onOpenBatterySettings = onOpenBatterySettings,
                        onOpenMediaAccess = onOpenMediaAccess,
                        onOpenAbout = { showAboutDialog = true },
                    )
                }
            }

            BottomGlassNav(
                active = activeTab,
                isDark = state.theme.isDark,
                onSelect = { activeTab = it },
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(horizontal = 19.dp, vertical = 6.dp),
            )
        }
    }

    if (showPairDialog) {
        PairDialog(
            peers = state.peers,
            onDismiss = { showPairDialog = false },
            onAddHost = onAddHost,
            onSelectPeer = { id ->
                selectedId = id
                showPairDialog = false
            },
            onPair = onPair,
            onAccept = onAccept,
            onReject = onReject,
            onDiscover = onDiscover,
        )
    }

    if (showClipboardDialog) {
        ClipboardDialog(
            entries = state.clipboardHistory,
            autoSync = state.pluginPrefs["clipboard"] ?: true,
            peer = activePeer,
            onToggleAutoSync = { onTogglePlugin("clipboard", it) },
            onSendCurrent = { activePeer?.let { onSendClipboard(it.id) } },
            onSendText = { text -> activePeer?.let { onSendClipboardText(it.id, text) } },
            onCopy = onCopyClipboard,
            onClear = onClearClipboard,
            onDismiss = { showClipboardDialog = false },
        )
    }

    if (showMediaDialog) {
        MediaDialog(
            media = state.remoteMedia,
            volume = state.desktopVolume,
            peer = activePeer,
            onAction = { act -> activePeer?.let { onMediaAction(it.id, act) } },
            onSetVolume = { vol -> activePeer?.let { onSetDesktopVolume(it.id, vol) } },
            onToggleMute = { activePeer?.let { onToggleDesktopMute(it.id) } },
            onDismiss = { showMediaDialog = false },
        )
    }

    if (showPermissionsDialog) {
        AlertDialog(
            onDismissRequest = { showPermissionsDialog = false },
            containerColor = surface,
            titleContentColor = fg,
            textContentColor = fg,
            title = { Text("Permissions & Plugins", color = fg) },
            text = {
                LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.height(320.dp)) {
                    item {
                        PermissionStatusRow(
                            title = "Notifications & Media Sync",
                            granted = state.mediaAccessGranted,
                            onGrant = { showPermissionsDialog = false; onOpenMediaAccess() },
                        )
                        Spacer(Modifier.height(6.dp))
                        PermissionStatusRow(
                            title = "Unrestricted Background",
                            granted = state.batteryUnrestricted,
                            onGrant = { showPermissionsDialog = false; onOpenBatterySettings() },
                        )
                        Spacer(Modifier.height(8.dp))
                        HorizontalDivider(color = border)
                    }
                    items(PluginEntries) { (key, label) ->
                        val enabled = state.pluginPrefs[key] ?: true
                        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                            Text(label, style = MaterialTheme.typography.bodySmall, color = fg, modifier = Modifier.weight(1f))
                            Switch(checked = enabled, onCheckedChange = { onTogglePlugin(key, it) })
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { showPermissionsDialog = false }) { Text("Done", color = accent) } },
        )
    }

    if (showEncryptionDialog) {
        val fp = activePeer?.let { onEncryptionInfo(it.id) } ?: "Unavailable"
        AlertDialog(
            onDismissRequest = { showEncryptionDialog = false },
            containerColor = surface,
            titleContentColor = fg,
            textContentColor = fg,
            title = { Text("Encryption Info", color = fg) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("TLS mutual authentication (EC P-256)", style = MaterialTheme.typography.bodySmall, color = fg2)
                    Text("Verification code: $fp", color = accent, style = MaterialTheme.typography.titleMedium)
                }
            },
            confirmButton = { TextButton(onClick = { showEncryptionDialog = false }) { Text("Close", color = accent) } },
        )
    }

    if (showAboutDialog) {
        AlertDialog(
            onDismissRequest = { showAboutDialog = false },
            containerColor = surface,
            titleContentColor = fg,
            textContentColor = fg,
            title = { Text("Dmon Plus", color = fg) },
            text = {
                Text(
                    "Version 0.5.0\nStandalone native Android companion built with Kotlin & Jetpack Compose.\nTheme: ${state.theme.name}",
                    style = MaterialTheme.typography.bodySmall,
                    color = fg2,
                )
            },
            confirmButton = { TextButton(onClick = { showAboutDialog = false }) { Text("Close", color = accent) } },
        )
    }
}

@Composable
private fun DevicesTab(
    state: EngineUiState,
    activePeer: PeerUiState?,
    showMenu: Boolean,
    onOpenDrawer: () -> Unit,
    onToggleMenu: () -> Unit,
    onDismissMenu: () -> Unit,
    onOpenPairDialog: () -> Unit,
    onRing: () -> Unit,
    onPing: () -> Unit,
    onOpenPermissions: () -> Unit,
    onOpenEncryption: () -> Unit,
    onUnpair: () -> Unit,
    onPair: () -> Unit,
    onAccept: () -> Unit,
    onReject: () -> Unit,
    onPickFile: () -> Unit,
    onClipboard: () -> Unit,
    onOpenMedia: () -> Unit,
    onOpenTransfer: (TransferRecord) -> Unit,
    onOpenMediaAccess: () -> Unit,
) {
    val cs = MaterialTheme.colorScheme
    val accent = cs.primary
    val onAccent = cs.onPrimary
    val surface = cs.surface
    val elevated = cs.surfaceVariant
    val border = cs.outline
    val fg = cs.onBackground
    val fg2 = cs.onSurfaceVariant

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 18.dp)
            .padding(top = 10.dp, bottom = 92.dp),
    ) {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            IconMenu(fg, Modifier.size(28.dp).clickable(onClick = onOpenDrawer))
            Spacer(Modifier.width(12.dp))
            Image(
                painter = painterResource(R.drawable.dmon_plus_icon),
                contentDescription = "Dmon Plus",
                modifier = Modifier.size(30.dp).clip(RoundedCornerShape(8.dp)),
            )
            Spacer(Modifier.width(10.dp))
            Text("Dmon Plus", style = MaterialTheme.typography.titleMedium, color = fg, maxLines = 1)
            Spacer(Modifier.weight(1f))

            Box {
                Surface(
                    shape = RoundedCornerShape(22.dp),
                    color = surface,
                    contentColor = fg,
                    border = BorderStroke(1.dp, border),
                    modifier = Modifier.clickable(onClick = onToggleMenu),
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(activePeer?.name ?: "Pair PC", style = MaterialTheme.typography.bodySmall, color = fg, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Spacer(Modifier.width(6.dp))
                        IconChevronDown(fg2, Modifier.size(14.dp))
                    }
                }
                DropdownMenu(
                    expanded = showMenu,
                    onDismissRequest = onDismissMenu,
                    modifier = Modifier.background(surface).border(1.dp, border, RoundedCornerShape(14.dp)),
                ) {
                    DropdownMenuItem(
                        text = {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconPlus(accent, Modifier.size(16.dp))
                                Spacer(Modifier.width(10.dp))
                                Text("Pair new device", style = MaterialTheme.typography.bodyMedium, color = fg)
                            }
                        },
                        onClick = onOpenPairDialog,
                    )
                    if (activePeer != null) {
                        HorizontalDivider(color = border)
                        DropdownMenuItem(text = { Text("Ring", style = MaterialTheme.typography.bodyMedium, color = fg) }, onClick = onRing)
                        DropdownMenuItem(text = { Text("Send ping", style = MaterialTheme.typography.bodyMedium, color = fg) }, onClick = onPing)
                        DropdownMenuItem(text = { Text("Plugin settings", style = MaterialTheme.typography.bodyMedium, color = fg) }, onClick = onOpenPermissions)
                        DropdownMenuItem(text = { Text("Encryption Info", style = MaterialTheme.typography.bodyMedium, color = fg) }, onClick = onOpenEncryption)
                        if (activePeer.paired) {
                            DropdownMenuItem(text = { Text("Unpair", style = MaterialTheme.typography.bodyMedium, color = fg) }, onClick = onUnpair)
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(22.dp))

        val headline = when {
            activePeer == null -> "No desktop\nconnected."
            activePeer.paired && activePeer.online -> "${activePeer.name} is\nconnected."
            activePeer.paired -> "${activePeer.name} is\noffline."
            else -> "Pair with\n${activePeer.name}."
        }
        Text(headline, style = MaterialTheme.typography.displaySmall, color = fg)
        Spacer(Modifier.height(10.dp))

        Row(verticalAlignment = Alignment.CenterVertically) {
            IconWifi(if (activePeer?.online == true) accent else fg2, Modifier.size(18.dp))
            Spacer(Modifier.width(10.dp))
            val subtitle = if (activePeer?.online == true) {
                "${state.batteryPercent}% battery · On your local network"
            } else {
                "${state.batteryPercent}% battery · Searching on Wi-Fi"
            }
            Text(subtitle, style = MaterialTheme.typography.bodySmall, color = fg2)
        }

        if (activePeer != null && !activePeer.paired) {
            Spacer(Modifier.height(14.dp))
            Surface(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(16.dp),
                color = surface,
                contentColor = fg,
                border = BorderStroke(1.dp, accent),
            ) {
                Column(Modifier.padding(14.dp)) {
                    if (!activePeer.verificationKey.isNullOrBlank()) {
                        Text("Verification code: ${activePeer.verificationKey}", color = accent, style = MaterialTheme.typography.bodyMedium)
                        Spacer(Modifier.height(8.dp))
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        if (activePeer.pairRequestedByPeer) {
                            Button(
                                onClick = onAccept,
                                modifier = Modifier.weight(1f),
                                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = onAccent),
                            ) { Text("Accept") }
                            OutlinedButton(onClick = onReject, modifier = Modifier.weight(1f), border = BorderStroke(1.dp, border)) {
                                Text("Reject", color = fg)
                            }
                        } else if (activePeer.pairRequestedByMe) {
                            OutlinedButton(onClick = onReject, modifier = Modifier.fillMaxWidth(), border = BorderStroke(1.dp, border)) {
                                Text("Cancel request", color = fg)
                            }
                        } else {
                            Button(
                                onClick = onPair,
                                modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = onAccent),
                            ) { Text("Pair ${activePeer.name}") }
                        }
                    }
                }
            }
        } else if (!state.mediaAccessGranted) {
            Spacer(Modifier.height(12.dp))
            Surface(
                modifier = Modifier.fillMaxWidth().clickable(onClick = onOpenMediaAccess),
                shape = RoundedCornerShape(14.dp),
                color = surface,
                contentColor = fg,
                border = BorderStroke(1.dp, border),
            ) {
                Row(Modifier.padding(horizontal = 14.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Enable media sync for Waybar waves", style = MaterialTheme.typography.bodySmall, color = fg2, modifier = Modifier.weight(1f))
                    Text("Allow", style = MaterialTheme.typography.labelMedium, color = accent)
                }
            }
        }

        Spacer(Modifier.height(22.dp))
        Text("Today", style = MaterialTheme.typography.titleMedium, color = fg)
        Spacer(Modifier.height(10.dp))

        LazyColumn(modifier = Modifier.weight(1f)) {
            if (state.transfers.isEmpty()) {
                item {
                    Text("Files you send or receive appear here.", style = MaterialTheme.typography.bodySmall, color = fg2, modifier = Modifier.padding(vertical = 12.dp))
                }
            } else {
                items(state.transfers.take(6), key = { it.id }) { transfer ->
                    TransferRow(transfer = transfer, onOpen = { onOpenTransfer(transfer) })
                    HorizontalDivider(color = border.copy(alpha = 0.55f))
                }
            }
        }

        Spacer(Modifier.height(12.dp))

        Surface(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(24.dp),
            color = cs.surfaceContainerLow,
            contentColor = fg,
            border = BorderStroke(1.dp, accent.copy(alpha = 0.72f)),
        ) {
            Column(Modifier.padding(10.dp)) {
                val canSend = activePeer?.paired == true && activePeer.online
                Button(
                    onClick = onPickFile,
                    enabled = canSend,
                    modifier = Modifier.fillMaxWidth().height(56.dp),
                    shape = RoundedCornerShape(18.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = accent,
                        contentColor = onAccent,
                        disabledContainerColor = elevated,
                        disabledContentColor = fg2,
                    ),
                ) {
                    IconFileArrow(color = if (canSend) onAccent else fg2, upload = true, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(10.dp))
                    Text("Send files to ${activePeer?.name ?: "PC"}", style = MaterialTheme.typography.titleMedium, fontSize = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }

                Spacer(Modifier.height(10.dp))

                Row(modifier = Modifier.fillMaxWidth().padding(bottom = 4.dp)) {
                    CommandTile("Clipboard", { IconClipboard(fg, Modifier.size(20.dp)) }, fg, onClipboard, Modifier.weight(1f))
                    CommandTile("PC media", { IconMusic(fg, Modifier.size(20.dp)) }, fg, onOpenMedia, Modifier.weight(1f))
                    CommandTile("Permissions", { IconLock(fg, Modifier.size(20.dp)) }, fg, onOpenPermissions, Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun TransfersTab(
    deviceName: String,
    transfers: List<TransferRecord>,
    onOpenDrawer: () -> Unit,
    onClear: () -> Unit,
    onOpenTransfer: (TransferRecord) -> Unit,
) {
    val cs = MaterialTheme.colorScheme
    Column(
        modifier = Modifier.fillMaxSize().padding(horizontal = 18.dp).padding(top = 10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconMenu(cs.onBackground, Modifier.size(28.dp).clickable(onClick = onOpenDrawer))
            Spacer(Modifier.width(14.dp))
            Text("Transfers", style = MaterialTheme.typography.headlineSmall, fontSize = 20.sp, color = cs.onBackground)
        }
        Spacer(Modifier.height(20.dp))
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Text(deviceName, style = MaterialTheme.typography.titleMedium, color = cs.onBackground, modifier = Modifier.weight(1f))
            OutlinedButton(onClick = onClear, enabled = transfers.isNotEmpty(), shape = RoundedCornerShape(20.dp), border = BorderStroke(1.dp, cs.outline)) {
                Text("Clear history", style = MaterialTheme.typography.bodySmall, color = cs.onBackground)
            }
        }
        Spacer(Modifier.height(10.dp))
        LazyColumn(modifier = Modifier.weight(1f), contentPadding = PaddingValues(bottom = 104.dp)) {
            if (transfers.isEmpty()) {
                item { Text("No transfers yet.", style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant, modifier = Modifier.padding(top = 16.dp)) }
            } else {
                items(transfers, key = { it.id }) { transfer ->
                    TransferRow(transfer = transfer, onOpen = { onOpenTransfer(transfer) })
                    HorizontalDivider(color = cs.outline.copy(alpha = 0.55f))
                }
            }
        }
    }
}

@Composable
private fun AlertsTab(alerts: List<AlertRecord>, onOpenDrawer: () -> Unit) {
    val cs = MaterialTheme.colorScheme
    Column(
        modifier = Modifier.fillMaxSize().padding(horizontal = 18.dp).padding(top = 10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconMenu(cs.onBackground, Modifier.size(28.dp).clickable(onClick = onOpenDrawer))
            Spacer(Modifier.width(14.dp))
            Text("Alerts", style = MaterialTheme.typography.headlineSmall, fontSize = 20.sp, color = cs.onBackground)
        }
        Spacer(Modifier.height(18.dp))
        LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp), contentPadding = PaddingValues(bottom = 104.dp)) {
            if (alerts.isEmpty()) {
                item { Text("No recent activity.", style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant) }
            } else {
                items(alerts, key = { it.id }) { alert ->
                    Surface(
                        shape = RoundedCornerShape(14.dp),
                        color = cs.surface,
                        contentColor = cs.onSurface,
                        border = BorderStroke(1.dp, cs.outline),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(formatTime(alert.timestampMs), style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant)
                            Spacer(Modifier.width(12.dp))
                            Text(alert.title, style = MaterialTheme.typography.bodyMedium, color = cs.onSurface, modifier = Modifier.weight(1f))
                        }
                    }
                }
            }
        }
    }
}

private val PluginEntries = listOf(
    "files" to "File sharing",
    "clipboard" to "Clipboard sync (2-way)",
    "notifications" to "Phone notifications",
    "media-control" to "Control desktop media",
    "desktop-volume" to "Control desktop volume",
    "phone-media" to "Waybar media waves",
    "ring" to "Find phone",
    "find-desktop" to "Find desktop",
    "theme" to "Share theme colours",
)

@Composable
private fun PermissionStatusRow(title: String, granted: Boolean, onGrant: () -> Unit) {
    val cs = MaterialTheme.colorScheme
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.bodySmall, color = cs.onSurface)
            Text(
                if (granted) "Granted" else "Tap to grant",
                style = MaterialTheme.typography.labelSmall,
                color = if (granted) cs.primary else cs.onSurfaceVariant,
            )
        }
        if (!granted) {
            TextButton(onClick = onGrant) { Text("Allow", color = cs.primary) }
        }
    }
}

@Composable
private fun SettingsTab(
    state: EngineUiState,
    onOpenDrawer: () -> Unit,
    onDiscover: () -> Unit,
    onAddHost: (String) -> Unit,
    onRemoveHost: (String) -> Unit,
    onSelectTheme: (DmonThemeColors) -> Unit,
    onToggleFollowPcTheme: (Boolean) -> Unit,
    onTogglePlugin: (String, Boolean) -> Unit,
    onSetDeviceName: (String) -> Unit,
    onCheckUpdates: () -> Unit,
    onInstallUpdate: () -> Unit,
    onOpenBatterySettings: () -> Unit,
    onOpenMediaAccess: () -> Unit,
    onOpenAbout: () -> Unit,
) {
    var ip by remember { mutableStateOf("") }
    var nameInput by remember(state.deviceName) { mutableStateOf(state.deviceName) }
    val cs = MaterialTheme.colorScheme
    val accent = cs.primary
    val fg = cs.onBackground
    val fg2 = cs.onSurfaceVariant

    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(horizontal = 18.dp).padding(top = 10.dp),
        contentPadding = PaddingValues(bottom = 104.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconMenu(fg, Modifier.size(28.dp).clickable(onClick = onOpenDrawer))
                Spacer(Modifier.width(14.dp))
                Text("Settings", style = MaterialTheme.typography.headlineSmall, fontSize = 20.sp, color = fg)
            }
            Spacer(Modifier.height(6.dp))
        }

        // All 12 official Dmon themes
        item {
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = cs.surface,
                contentColor = fg,
                border = BorderStroke(1.dp, cs.outline),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(16.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("Dmon Themes", style = MaterialTheme.typography.titleMedium, color = fg)
                            Text("Active: ${state.theme.name}", style = MaterialTheme.typography.bodySmall, color = fg2)
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                        Text("Follow PC theme", style = MaterialTheme.typography.bodySmall, color = fg, modifier = Modifier.weight(1f))
                        Switch(checked = state.followPcTheme, onCheckedChange = onToggleFollowPcTheme)
                    }
                    Spacer(Modifier.height(12.dp))
                    for (pair in DmonThemes.chunked(2)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth().padding(bottom = 10.dp)) {
                            for (theme in pair) {
                                val selected = state.theme.name == theme.name
                                Surface(
                                    modifier = Modifier.weight(1f).clickable { onSelectTheme(theme) },
                                    shape = RoundedCornerShape(12.dp),
                                    color = Color(theme.bg1),
                                    border = BorderStroke(if (selected) 2.dp else 1.dp, if (selected) accent else Color(theme.border)),
                                ) {
                                    Row(
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 10.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Box(Modifier.size(16.dp).clip(CircleShape).background(Color(theme.accent)))
                                        Spacer(Modifier.width(8.dp))
                                        Text(
                                            text = theme.name.removePrefix("Dmon "),
                                            style = MaterialTheme.typography.labelMedium,
                                            color = Color(theme.fg),
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        item {
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = cs.surface,
                contentColor = fg,
                border = BorderStroke(1.dp, cs.outline),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(16.dp)) {
                    Text("Direct PC IP", style = MaterialTheme.typography.titleMedium, color = fg)
                    Spacer(Modifier.height(8.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(
                            value = ip,
                            onValueChange = { ip = it },
                            placeholder = { Text("192.168.29.15", style = MaterialTheme.typography.bodySmall, color = fg2) },
                            singleLine = true,
                            modifier = Modifier.weight(1f),
                        )
                        Spacer(Modifier.width(8.dp))
                        Button(
                            onClick = { onAddHost(ip); ip = "" },
                            enabled = ip.isNotBlank(),
                            colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = cs.onPrimary),
                        ) { Text("Add") }
                    }
                    for (host in state.customHosts) {
                        Row(Modifier.fillMaxWidth().padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(host, style = MaterialTheme.typography.bodySmall, color = fg, modifier = Modifier.weight(1f))
                            TextButton(onClick = { onRemoveHost(host) }) { Text("Remove", fontSize = 12.sp, color = fg2) }
                        }
                    }
                }
            }
        }

        item {
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = cs.surface,
                contentColor = fg,
                border = BorderStroke(1.dp, cs.outline),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Device name", style = MaterialTheme.typography.titleMedium, color = fg)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(
                            value = nameInput,
                            onValueChange = { nameInput = it },
                            singleLine = true,
                            modifier = Modifier.weight(1f),
                        )
                        Spacer(Modifier.width(8.dp))
                        Button(
                            onClick = { onSetDeviceName(nameInput) },
                            enabled = nameInput.isNotBlank() && nameInput != state.deviceName,
                            colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = cs.onPrimary),
                        ) { Text("Save") }
                    }
                }
            }
        }

        item {
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = cs.surface,
                contentColor = fg,
                border = BorderStroke(1.dp, cs.outline),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("System Permissions", style = MaterialTheme.typography.titleMedium, color = fg)
                    PermissionStatusRow("Notifications & Media Sync", state.mediaAccessGranted, onOpenMediaAccess)
                    HorizontalDivider(color = cs.outline.copy(alpha = 0.5f))
                    PermissionStatusRow("Unrestricted Background", state.batteryUnrestricted, onOpenBatterySettings)
                }
            }
        }

        item {
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = cs.surface,
                contentColor = fg,
                border = BorderStroke(1.dp, cs.outline),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("Features & Plugins", style = MaterialTheme.typography.titleMedium, color = fg)
                    Spacer(Modifier.height(4.dp))
                    for ((key, label) in PluginEntries) {
                        val enabled = state.pluginPrefs[key] ?: true
                        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                            Text(label, style = MaterialTheme.typography.bodySmall, color = fg, modifier = Modifier.weight(1f))
                            Switch(checked = enabled, onCheckedChange = { onTogglePlugin(key, it) })
                        }
                    }
                }
            }
        }

        item {
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = cs.surface,
                contentColor = fg,
                border = BorderStroke(1.dp, cs.outline),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Updates (OTA)", style = MaterialTheme.typography.titleMedium, color = fg)
                    Text(
                        "Installed: v${state.ota.currentVersion} · ${state.ota.status}",
                        style = MaterialTheme.typography.bodySmall,
                        color = if (state.ota.available != null) accent else fg2,
                    )
                    if (state.ota.downloading) {
                        LinearProgressIndicator(
                            progress = { state.ota.progress },
                            modifier = Modifier.fillMaxWidth(),
                            color = accent,
                        )
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(
                            onClick = onCheckUpdates,
                            enabled = !state.ota.checking && !state.ota.downloading,
                            modifier = Modifier.weight(1f),
                            shape = RoundedCornerShape(12.dp),
                            border = BorderStroke(1.dp, cs.outline),
                        ) {
                            Text(if (state.ota.checking) "Checking…" else "Check", color = fg)
                        }
                        if (state.ota.available != null) {
                            Button(
                                onClick = onInstallUpdate,
                                enabled = !state.ota.downloading,
                                modifier = Modifier.weight(1f),
                                shape = RoundedCornerShape(12.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = cs.onPrimary),
                            ) {
                                Text("Install v${state.ota.available.version}")
                            }
                        }
                    }
                }
            }
        }

        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(bottom = 8.dp)) {
                OutlinedButton(onClick = onDiscover, modifier = Modifier.weight(1f), shape = RoundedCornerShape(14.dp), border = BorderStroke(1.dp, cs.outline)) {
                    Text("Rescan Wi-Fi", color = fg)
                }
                OutlinedButton(onClick = onOpenAbout, modifier = Modifier.weight(1f), shape = RoundedCornerShape(14.dp), border = BorderStroke(1.dp, cs.outline)) {
                    Text("About", color = fg)
                }
            }
        }
    }
}

@Composable
private fun TransferRow(transfer: TransferRecord, onOpen: () -> Unit) {
    val cs = MaterialTheme.colorScheme
    Row(modifier = Modifier.fillMaxWidth().padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(formatTime(transfer.timestampMs), style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant)
        Spacer(Modifier.width(12.dp))
        IconFileArrow(color = cs.onBackground, upload = transfer.direction == "sent", modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(transfer.name, style = MaterialTheme.typography.bodyMedium, color = cs.onBackground, maxLines = 1, overflow = TextOverflow.Ellipsis)
            val sub = if (transfer.direction == "received") {
                "Received, ${formatSize(transfer.sizeBytes)}"
            } else {
                "Saved on ${transfer.deviceName}, ${formatSize(transfer.sizeBytes)}"
            }
            Text(sub, style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant)
        }
        if (transfer.direction == "received" && transfer.uri != null) {
            Spacer(Modifier.width(10.dp))
            Text("Open", style = MaterialTheme.typography.labelMedium, color = cs.primary, modifier = Modifier.clickable(onClick = onOpen).padding(4.dp))
        }
    }
}

@Composable
private fun CommandTile(label: String, icon: @Composable () -> Unit, textColor: Color, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Column(
        modifier = modifier.clip(RoundedCornerShape(14.dp)).clickable(onClick = onClick).padding(vertical = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        icon()
        Spacer(Modifier.height(6.dp))
        Text(label, style = MaterialTheme.typography.labelSmall, color = textColor, maxLines = 1)
    }
}

@Composable
private fun DrawerLink(label: String, icon: @Composable () -> Unit, textColor: Color, onClick: () -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).clickable(onClick = onClick).padding(horizontal = 8.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        icon()
        Spacer(Modifier.width(14.dp))
        Text(label, style = MaterialTheme.typography.bodyMedium, color = textColor)
    }
}

@Composable
private fun BottomGlassNav(active: NavTab, isDark: Boolean, onSelect: (NavTab) -> Unit, modifier: Modifier = Modifier) {
    val cs = MaterialTheme.colorScheme
    val haptics = LocalHapticFeedback.current
    val shape = RoundedCornerShape(50)
    val fill = if (isDark) Color(0xFF121212) else Color(0xFFFAFAFA)
    val veil = if (isDark) 0.40f else 0.76f
    val rim = Brush.verticalGradient(
        listOf(
            Color.White.copy(alpha = if (isDark) 0.24f else 0.75f),
            Color.White.copy(alpha = 0.035f),
            Color.White.copy(alpha = 0.12f),
        ),
    )
    val outline = if (isDark) Color.Transparent else cs.onSurface.copy(alpha = 0.10f)
    val selectionBg = (if (isDark) Color.White else Color.Black).copy(alpha = 0.14f)
    val selectionLine = (if (isDark) Color.White else Color.Black).copy(alpha = 0.12f)
    val items = listOf(
        NavTab.Devices to "Devices",
        NavTab.Transfers to "Transfers",
        NavTab.Alerts to "Alerts",
        NavTab.Settings to "Settings",
    )
    val selectedIndex = items.indexOfFirst { it.first == active }.coerceAtLeast(0)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(62.dp)
            .shadow(if (isDark) 3.dp else 6.dp, shape, clip = false)
            .clip(shape)
            .background(fill.copy(alpha = veil))
            .border(0.5.dp, rim, shape)
            .border(0.75.dp, outline, shape),
    ) {
        BoxWithConstraints(modifier = Modifier.fillMaxSize().padding(2.dp)) {
            val width = (maxWidth - 18.dp) / 4
            val target = (width + 6.dp) * selectedIndex
            val position by animateDpAsState(
                targetValue = target,
                animationSpec = spring(dampingRatio = 0.68f, stiffness = 420f),
                label = "Liquid tab travel",
            )
            // Sliding liquid active capsule
            Box(
                modifier = Modifier
                    .offset(x = position + 3.dp)
                    .width((width - 6.dp).coerceAtLeast(1.dp))
                    .fillMaxHeight()
                    .padding(vertical = 3.dp)
                    .clip(RoundedCornerShape(50))
                    .background(selectionBg)
                    .border(0.5.dp, selectionLine, RoundedCornerShape(50)),
            )

            Row(
                modifier = Modifier.fillMaxSize(),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                for ((tab, label) in items) {
                    val selected = active == tab
                    val interaction = remember { MutableInteractionSource() }
                    val pressed by interaction.collectIsPressedAsState()
                    val pressScale by animateFloatAsState(
                        targetValue = if (pressed) 1f else 0f,
                        animationSpec = spring(dampingRatio = 0.8f, stiffness = 450f),
                        label = "Tab press",
                    )
                    val ink = if (selected) {
                        cs.primary
                    } else {
                        (if (isDark) Color.White else Color.Black).copy(alpha = if (isDark) 0.65f else 0.72f)
                    }
                    Column(
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight()
                            .graphicsLayer {
                                scaleX = 1f - 0.015f * pressScale
                                scaleY = 1f - 0.025f * pressScale
                            }
                            .clip(RoundedCornerShape(50))
                            .clickable(interactionSource = interaction, indication = null) {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onSelect(tab)
                            }
                            .padding(vertical = 5.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center,
                    ) {
                        when (tab) {
                            NavTab.Devices -> IconDevices(ink, Modifier.size(21.dp), bgColor = Color.Transparent)
                            NavTab.Transfers -> IconTransfers(ink, Modifier.size(21.dp))
                            NavTab.Alerts -> IconBell(ink, Modifier.size(21.dp))
                            NavTab.Settings -> IconSettings(ink, Modifier.size(21.dp))
                        }
                        Spacer(Modifier.height(2.dp))
                        Text(label, style = MaterialTheme.typography.labelSmall, color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        }
    }
}

@Composable
private fun PairDialog(
    peers: List<PeerUiState>,
    onDismiss: () -> Unit,
    onAddHost: (String) -> Unit,
    onSelectPeer: (String) -> Unit,
    onPair: (String) -> Unit,
    onAccept: (String) -> Unit,
    onReject: (String) -> Unit,
    onDiscover: () -> Unit,
) {
    val cs = MaterialTheme.colorScheme
    var ip by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = cs.surface,
        titleContentColor = cs.onSurface,
        textContentColor = cs.onSurface,
        title = { Text("Pair new device", color = cs.onSurface) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = ip,
                        onValueChange = { ip = it },
                        placeholder = { Text("PC IP", style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant) },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    Spacer(Modifier.width(8.dp))
                    Button(
                        onClick = { onAddHost(ip); ip = "" },
                        enabled = ip.isNotBlank(),
                        colors = ButtonDefaults.buttonColors(containerColor = cs.primary, contentColor = cs.onPrimary),
                    ) { Text("Go") }
                }
                for (peer in peers) {
                    Surface(shape = RoundedCornerShape(12.dp), color = cs.surfaceVariant, contentColor = cs.onSurface, modifier = Modifier.fillMaxWidth()) {
                        Row(Modifier.padding(12.dp).clickable { onSelectPeer(peer.id) }, verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(peer.name, style = MaterialTheme.typography.bodyMedium, color = cs.onSurface)
                                Text(if (peer.paired) "Paired" else peer.verificationKey ?: "Unpaired", style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant)
                            }
                            if (!peer.paired) {
                                if (peer.pairRequestedByPeer) {
                                    TextButton(onClick = { onAccept(peer.id) }) { Text("Accept", color = cs.primary) }
                                    TextButton(onClick = { onReject(peer.id) }) { Text("Reject", color = cs.onSurfaceVariant) }
                                } else {
                                    TextButton(onClick = { onPair(peer.id) }) { Text("Pair", color = cs.primary) }
                                }
                            }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDiscover) { Text("Rescan", color = cs.primary) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Close", color = cs.onSurfaceVariant) } },
    )
}

@Composable
private fun ClipboardDialog(
    entries: List<org.dmon.plus.net.ClipboardEntry>,
    autoSync: Boolean,
    peer: PeerUiState?,
    onToggleAutoSync: (Boolean) -> Unit,
    onSendCurrent: () -> Unit,
    onSendText: (String) -> Unit,
    onCopy: (String) -> Unit,
    onClear: () -> Unit,
    onDismiss: () -> Unit,
) {
    val cs = MaterialTheme.colorScheme
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = cs.surface,
        titleContentColor = cs.onSurface,
        textContentColor = cs.onSurface,
        title = {
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Text("Clipboard", color = cs.onSurface, modifier = Modifier.weight(1f))
                if (entries.isNotEmpty()) {
                    TextButton(onClick = onClear) { Text("Clear", color = cs.onSurfaceVariant, style = MaterialTheme.typography.labelSmall) }
                }
            }
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                    Text("2-way auto-sync", style = MaterialTheme.typography.bodySmall, color = cs.onSurface, modifier = Modifier.weight(1f))
                    Switch(checked = autoSync, onCheckedChange = onToggleAutoSync)
                }
                Button(
                    onClick = onSendCurrent,
                    enabled = peer?.online == true && peer.paired,
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = cs.primary, contentColor = cs.onPrimary),
                ) { Text("Send current clipboard") }
                HorizontalDivider(color = cs.outline.copy(alpha = 0.5f))
                LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.height(210.dp)) {
                    if (entries.isEmpty()) {
                        item {
                            Text("Clipboard history appears here.", style = MaterialTheme.typography.bodySmall, color = cs.onSurfaceVariant)
                        }
                    } else {
                        items(entries, key = { it.id }) { entry ->
                            Surface(
                                shape = RoundedCornerShape(12.dp),
                                color = cs.surfaceVariant,
                                contentColor = cs.onSurface,
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Column(Modifier.padding(10.dp)) {
                                    Text(entry.text, style = MaterialTheme.typography.bodySmall, color = cs.onSurface, maxLines = 3, overflow = TextOverflow.Ellipsis)
                                    Spacer(Modifier.height(4.dp))
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Text(
                                            "${formatTime(entry.timestampMs)} · ${if (entry.direction == "received") "From" else "To"} ${entry.deviceName}",
                                            style = MaterialTheme.typography.labelSmall,
                                            color = cs.onSurfaceVariant,
                                            modifier = Modifier.weight(1f),
                                        )
                                        TextButton(onClick = { onCopy(entry.text) }) { Text("Copy", color = cs.primary, style = MaterialTheme.typography.labelSmall) }
                                        TextButton(onClick = { onSendText(entry.text) }) { Text("Send", color = cs.primary, style = MaterialTheme.typography.labelSmall) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Done", color = cs.primary) } },
    )
}

@Composable
private fun MediaWaveBars(isPlaying: Boolean, color: Color, mutedColor: Color, modifier: Modifier = Modifier) {
    val transition = rememberInfiniteTransition(label = "media_waves")
    val phase by transition.animateFloat(
        initialValue = 0f,
        targetValue = (2 * Math.PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(1200, easing = LinearEasing), RepeatMode.Restart),
        label = "wave_phase",
    )
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val barCount = 9
        for (i in 0 until barCount) {
            val h = if (isPlaying) {
                val v = kotlin.math.sin((phase + i * 0.72f).toDouble()).toFloat() * 0.5f + 0.5f
                val w = kotlin.math.cos((phase * 0.6f + i * 1.1f).toDouble()).toFloat() * 0.5f + 0.5f
                (8f + (v * 0.65f + w * 0.35f) * 26f).dp
            } else {
                6.dp
            }
            Box(
                modifier = Modifier
                    .width(4.dp)
                    .height(h)
                    .clip(RoundedCornerShape(50))
                    .background(if (isPlaying) color else mutedColor.copy(alpha = 0.55f)),
            )
        }
    }
}

@Composable
private fun MediaDialog(
    media: org.dmon.plus.net.RemoteMediaState,
    volume: org.dmon.plus.net.DesktopVolumeState,
    peer: PeerUiState?,
    onAction: (String) -> Unit,
    onSetVolume: (Int) -> Unit,
    onToggleMute: () -> Unit,
    onDismiss: () -> Unit,
) {
    val cs = MaterialTheme.colorScheme
    val pct = ((volume.volume * 100f) / volume.maxVolume.coerceAtLeast(1)).toInt().coerceIn(0, 100)
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = cs.surface,
        titleContentColor = cs.onSurface,
        textContentColor = cs.onSurface,
        shape = RoundedCornerShape(26.dp),
        title = {
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Box(
                    Modifier
                        .size(8.dp)
                        .clip(CircleShape)
                        .background(if (media.isPlaying) cs.primary else cs.onSurfaceVariant.copy(alpha = 0.5f)),
                )
                Spacer(Modifier.width(8.dp))
                Text(
                    text = media.player.ifBlank { peer?.name ?: "PC" }.uppercase(Locale.getDefault()),
                    style = MaterialTheme.typography.labelMedium,
                    color = cs.primary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = if (media.isPlaying) "Playing" else "Paused",
                    style = MaterialTheme.typography.labelSmall,
                    color = cs.onSurfaceVariant,
                    maxLines = 1,
                )
            }
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.fillMaxWidth()) {
                // Hero card with live wave bars + clean ellipsis title/artist
                Surface(
                    shape = RoundedCornerShape(18.dp),
                    color = cs.surfaceVariant,
                    border = BorderStroke(1.dp, cs.outline.copy(alpha = 0.6f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(
                            modifier = Modifier
                                .size(56.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(cs.primary.copy(alpha = 0.14f))
                                .border(1.dp, cs.primary.copy(alpha = 0.30f), RoundedCornerShape(14.dp)),
                            contentAlignment = Alignment.Center,
                        ) {
                            MediaWaveBars(
                                isPlaying = media.isPlaying,
                                color = cs.primary,
                                mutedColor = cs.onSurfaceVariant,
                                modifier = Modifier.height(34.dp),
                            )
                        }
                        Spacer(Modifier.width(14.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = media.title.ifBlank { "Nothing playing" },
                                style = MaterialTheme.typography.titleMedium,
                                fontSize = 15.sp,
                                color = cs.onSurface,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                            Spacer(Modifier.height(3.dp))
                            Text(
                                text = media.artist.ifBlank { peer?.name ?: "Desktop media" },
                                style = MaterialTheme.typography.bodySmall,
                                color = cs.onSurfaceVariant,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }

                // Icon transport controls
                Row(
                    horizontalArrangement = Arrangement.SpaceEvenly,
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp),
                ) {
                    Surface(
                        shape = CircleShape,
                        color = cs.surfaceVariant,
                        border = BorderStroke(1.dp, cs.outline.copy(alpha = 0.6f)),
                        modifier = Modifier.size(48.dp).clickable { onAction("Previous") },
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            IconPrev(cs.onSurface, Modifier.size(20.dp))
                        }
                    }
                    Surface(
                        shape = CircleShape,
                        color = cs.primary,
                        modifier = Modifier.size(62.dp).clickable { onAction("PlayPause") },
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            if (media.isPlaying) {
                                IconPause(cs.onPrimary, Modifier.size(24.dp))
                            } else {
                                IconPlay(cs.onPrimary, Modifier.size(24.dp))
                            }
                        }
                    }
                    Surface(
                        shape = CircleShape,
                        color = cs.surfaceVariant,
                        border = BorderStroke(1.dp, cs.outline.copy(alpha = 0.6f)),
                        modifier = Modifier.size(48.dp).clickable { onAction("Next") },
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            IconNext(cs.onSurface, Modifier.size(20.dp))
                        }
                    }
                }

                HorizontalDivider(color = cs.outline.copy(alpha = 0.5f))

                // Volume row with icon button, percentage, and slider
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                        Box(
                            modifier = Modifier
                                .size(34.dp)
                                .clip(CircleShape)
                                .clickable(onClick = onToggleMute),
                            contentAlignment = Alignment.Center,
                        ) {
                            IconVolume(if (volume.muted) cs.onSurfaceVariant else cs.primary, volume.muted, Modifier.size(20.dp))
                        }
                        Spacer(Modifier.width(6.dp))
                        Text(
                            text = if (volume.muted) "Muted" else "PC Volume",
                            style = MaterialTheme.typography.bodySmall,
                            color = cs.onSurface,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f),
                        )
                        Text(
                            text = "$pct%",
                            style = MaterialTheme.typography.labelMedium,
                            color = if (volume.muted) cs.onSurfaceVariant else cs.primary,
                            maxLines = 1,
                        )
                    }
                    Slider(
                        value = volume.volume.toFloat(),
                        onValueChange = { onSetVolume(it.toInt()) },
                        valueRange = 0f..volume.maxVolume.toFloat(),
                    )
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Done", color = cs.primary) } },
    )
}

private fun formatTime(ms: Long): String =
    SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(ms))

private fun formatSize(bytes: Long): String = when {
    bytes >= 1_048_576 -> String.format(Locale.getDefault(), "%.1f MB", bytes / 1_048_576.0)
    bytes >= 1_024 -> String.format(Locale.getDefault(), "%.0f kB", bytes / 1_024.0)
    else -> "$bytes B"
}
