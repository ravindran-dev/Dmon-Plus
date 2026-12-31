// SPDX-License-Identifier: MIT
package org.dmon.plus.net

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.dmon.plus.DmonPlusApp

/**
 * Grants access to active MediaSessions (YouTube, YouTube Music, Hertix, etc.)
 * and forwards phone notifications to the connected desktop when enabled.
 */
class MediaBridgeService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        sbn ?: return
        if (sbn.packageName == packageName || sbn.isOngoing) return
        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        if (title.isEmpty() && text.isEmpty()) return
        val appLabel = runCatching {
            val ai = packageManager.getApplicationInfo(sbn.packageName, 0)
            packageManager.getApplicationLabel(ai).toString()
        }.getOrDefault(sbn.packageName)
        (application as? DmonPlusApp)?.engine?.onNotificationPosted(
            id = sbn.key ?: "${sbn.packageName}:${sbn.id}",
            appName = appLabel,
            title = title,
            text = text,
            timeMs = sbn.postTime,
        )
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        sbn ?: return
        if (sbn.packageName == packageName) return
        (application as? DmonPlusApp)?.engine?.onNotificationRemoved(
            id = sbn.key ?: "${sbn.packageName}:${sbn.id}",
        )
    }
}
