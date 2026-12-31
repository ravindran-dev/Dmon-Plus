// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import org.dmon.plus.protocol.Packet
import org.json.JSONArray
import org.json.JSONObject

class MediaBridge(
    private val context: Context,
    private val onPacket: (Packet) -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val manager = context.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
    private val listenerComponent = ComponentName(context, MediaBridgeService::class.java)
    private val controllers = linkedMapOf<String, MediaController>()
    private val callbacks = linkedMapOf<String, MediaController.Callback>()
    private var started = false

    private val sessionsListener = MediaSessionManager.OnActiveSessionsChangedListener { list ->
        handler.post { updateControllers(list.orEmpty()) }
    }

    fun hasAccess(): Boolean {
        val enabled = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners").orEmpty()
        return enabled.contains(listenerComponent.flattenToString()) || enabled.contains(context.packageName)
    }

    fun start() {
        if (started || !hasAccess()) return
        val m = manager ?: return
        runCatching {
            m.addOnActiveSessionsChangedListener(sessionsListener, listenerComponent, handler)
            started = true
            updateControllers(m.getActiveSessions(listenerComponent))
        }
    }

    fun stop() {
        if (!started) return
        started = false
        runCatching { manager?.removeOnActiveSessionsChangedListener(sessionsListener) }
        for ((name, controller) in controllers) {
            callbacks[name]?.let { runCatching { controller.unregisterCallback(it) } }
        }
        controllers.clear()
        callbacks.clear()
    }

    fun refresh() {
        if (!started && hasAccess()) {
            start()
            return
        }
        if (!started) return
        runCatching {
            manager?.getActiveSessions(listenerComponent)?.let { updateControllers(it) }
        }
    }

    fun sendPlayerList() {
        val names = controllers.keys.toList()
        onPacket(
            Packet(
                type = Packet.TYPE_MPRIS,
                body = JSONObject()
                    .put("playerList", JSONArray(names))
                    .put("supportAlbumArtPayload", false),
            ),
        )
        for (name in names) {
            sendPlayerStatus(name)
        }
    }

    fun handleRequest(packet: Packet) {
        if (packet.body.optBoolean("requestPlayerList", false)) {
            refresh()
            sendPlayerList()
            return
        }
        val requested = packet.stringOrNull("player")
        val targetName = if (!requested.isNullOrBlank() && controllers.containsKey(requested)) {
            requested
        } else {
            preferredPlayerName()
        } ?: return

        if (packet.body.optBoolean("requestNowPlaying", false)) {
            sendPlayerStatus(targetName)
        }

        val controller = controllers[targetName] ?: return
        val controls = controller.transportControls
        when (packet.stringOrNull("action")) {
            "Play" -> controls.play()
            "Pause" -> controls.pause()
            "PlayPause" -> {
                val state = controller.playbackState?.state
                if (state == PlaybackState.STATE_PLAYING) controls.pause() else controls.play()
            }
            "Next" -> controls.skipToNext()
            "Previous" -> controls.skipToPrevious()
            "Stop" -> controls.stop()
        }
        if (packet.body.has("SetPosition")) {
            val pos = packet.body.optLong("SetPosition", -1L)
            if (pos >= 0) controls.seekTo(pos)
        }
    }

    private fun preferredPlayerName(): String? {
        for ((name, controller) in controllers) {
            if (controller.playbackState?.state == PlaybackState.STATE_PLAYING) return name
        }
        return controllers.keys.firstOrNull()
    }

    private fun updateControllers(list: List<MediaController>) {
        val next = linkedMapOf<String, MediaController>()
        for (controller in list) {
            val label = friendlyName(controller.packageName)
            if (!next.containsKey(label)) {
                next[label] = controller
            }
        }
        val removed = controllers.keys - next.keys
        for (name in removed) {
            callbacks.remove(name)?.let { cb ->
                controllers[name]?.let { runCatching { it.unregisterCallback(cb) } }
            }
            controllers.remove(name)
        }
        for ((name, controller) in next) {
            if (controllers[name]?.sessionToken == controller.sessionToken) continue
            callbacks.remove(name)?.let { cb ->
                controllers[name]?.let { runCatching { it.unregisterCallback(cb) } }
            }
            controllers[name] = controller
            val cb = object : MediaController.Callback() {
                override fun onPlaybackStateChanged(state: PlaybackState?) {
                    sendPlayerStatus(name)
                }

                override fun onMetadataChanged(metadata: MediaMetadata?) {
                    sendPlayerStatus(name)
                }
            }
            callbacks[name] = cb
            runCatching { controller.registerCallback(cb, handler) }
        }
        sendPlayerList()
    }

    private fun sendPlayerStatus(name: String) {
        val controller = controllers[name] ?: return
        val metadata = controller.metadata
        val playback = controller.playbackState
        val title = metadata?.getString(MediaMetadata.METADATA_KEY_TITLE)
            ?: metadata?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE)
            ?: ""
        val artist = metadata?.getString(MediaMetadata.METADATA_KEY_ARTIST)
            ?: metadata?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
            ?: metadata?.getString(MediaMetadata.METADATA_KEY_AUTHOR)
            ?: ""
        val album = metadata?.getString(MediaMetadata.METADATA_KEY_ALBUM) ?: ""
        val length = metadata?.getLong(MediaMetadata.METADATA_KEY_DURATION) ?: 0L
        val pos = playback?.position?.coerceAtLeast(0L) ?: 0L
        val isPlaying = playback?.state == PlaybackState.STATE_PLAYING
        val nowPlaying = if (artist.isNotBlank() && title.isNotBlank()) "$artist - $title" else title
        val actions = playback?.actions ?: 0L

        val body = JSONObject()
            .put("player", name)
            .put("title", title)
            .put("artist", artist)
            .put("album", album)
            .put("nowPlaying", nowPlaying)
            .put("isPlaying", isPlaying)
            .put("length", length.coerceAtLeast(0L))
            .put("pos", pos)
            .put("canPlay", true)
            .put("canPause", true)
            .put("canGoNext", (actions and PlaybackState.ACTION_SKIP_TO_NEXT) != 0L || true)
            .put("canGoPrevious", (actions and PlaybackState.ACTION_SKIP_TO_PREVIOUS) != 0L || true)
            .put("canSeek", (actions and PlaybackState.ACTION_SEEK_TO) != 0L && length > 0L)
            .put("packageName", controller.packageName)

        onPacket(Packet(type = Packet.TYPE_MPRIS, body = body))
    }

    private fun friendlyName(pkg: String): String = when (pkg) {
        "com.google.android.youtube" -> "YouTube"
        "com.google.android.apps.youtube.music" -> "YouTube Music"
        "dev.ravindran.ythub.mobile" -> "Hertix"
        "com.spotify.music" -> "Spotify"
        "com.zionhuang.music" -> "InnerTune"
        else -> pkg.substringAfterLast('.').replaceFirstChar { it.uppercase() }
    }
}
