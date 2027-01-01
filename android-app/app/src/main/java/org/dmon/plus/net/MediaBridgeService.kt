// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.dmon.plus.DmonPlusApp
import java.util.concurrent.ConcurrentHashMap

/**
 * Grants access to active MediaSessions (YouTube, YouTube Music, Hertix, etc.)
 * and forwards phone notifications to the connected desktop when enabled.
 */
class MediaBridgeService : NotificationListenerService() {
    private val forwardedNotifications = ConcurrentHashMap<String, String>()
    private val recentContents = ConcurrentHashMap<String, Long>()

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        sbn ?: return
        if (sbn.packageName == packageName || sbn.isOngoing) return
        if ((sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        if (title.isEmpty() && text.isEmpty()) return
        val appLabel = runCatching {
            val ai = packageManager.getApplicationInfo(sbn.packageName, 0)
            packageManager.getApplicationLabel(ai).toString()
        }.getOrDefault(sbn.packageName)
        val id = sbn.key ?: "${sbn.packageName}:${sbn.id}"
        val content = "$appLabel\u0000$title\u0000$text"
        if (forwardedNotifications.put(id, content) == content) return
        val now = System.currentTimeMillis()
        val last = recentContents.put(content, now)
        if (last != null && now - last < 5000L) return
        (application as? DmonPlusApp)?.engine?.onNotificationPosted(
            id = id,
            appName = appLabel,
            title = title,
            text = text,
            timeMs = sbn.postTime,
        )
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        sbn ?: return
        if (sbn.packageName == packageName) return
        val id = sbn.key ?: "${sbn.packageName}:${sbn.id}"
        forwardedNotifications.remove(id)
        (application as? DmonPlusApp)?.engine?.onNotificationRemoved(
            id = id,
        )
    }
}
