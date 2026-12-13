package com.goplay.goplay_test

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context

/**
 * The parent's phone notifications ("Adam's protection is off", "Adam's phone is connected" …).
 * While GoPlay is open (or in the background) they come over the live connection; when the app is closed,
 * Firebase will bring them (later).
 */
object ParentNotify {
    private const val CH = "goplay_parent"
    private const val BRAND = 0xFF2F80ED.toInt()

    fun show(c: Context, id: String, title: String, text: String, alert: Boolean) {
        val nm = c.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CH) == null)
            nm.createNotificationChannel(NotificationChannel(CH, if (com.goplay.lock.Prefs.get(c).ar()) "عن ولادك" else "About your children", NotificationManager.IMPORTANCE_HIGH))
        val open = c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
            PendingIntent.getActivity(c, 2, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val n = Notification.Builder(c, CH)
            .setSmallIcon(com.goplay.lock.R.drawable.ic_stat_goplay)
            .setColor(if (alert) 0xFFE5484D.toInt() else BRAND)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setCategory(if (alert) Notification.CATEGORY_ALARM else Notification.CATEGORY_STATUS)
            .apply { if (open != null) setContentIntent(open) }
            .build()
        runCatching { nm.notify(id.hashCode(), n) }
    }
}
