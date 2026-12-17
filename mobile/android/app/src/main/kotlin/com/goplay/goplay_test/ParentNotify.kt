package com.goplay.goplay_test

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator

/**
 * The parent's phone notifications ("Adam's protection is off", "Adam's phone is connected" …).
 * While GoPlay is open (or in the background) they come over the live connection; when the app is closed,
 * Firebase will bring them (later).
 *
 * GoPlay open ([foreground]): phones like Xiaomi never pop up or ring for the app on the screen, so the app
 * shows its own card at the top, and here we ring + buzz ourselves; the phone notification goes in quietly.
 * GoPlay in the background: a normal heads-up notification with sound and vibration.
 */
object ParentNotify {
    private const val CH = "goplay_parent_v2" // v1 had no vibration (a channel can't be changed once made)
    private const val CH_QUIET = "goplay_parent_quiet"
    private const val BRAND = 0xFF2F80ED.toInt()

    @Volatile var foreground = false // MainActivity sets it in onResume / onPause

    private fun channels(c: Context, nm: NotificationManager) {
        val ar = com.goplay.lock.Prefs.get(c).ar()
        nm.deleteNotificationChannel("goplay_parent")
        if (nm.getNotificationChannel(CH) == null)
            nm.createNotificationChannel(NotificationChannel(CH, if (ar) "عن ولادك" else "About your children", NotificationManager.IMPORTANCE_HIGH).apply {
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 250, 120, 250)
                setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                    AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            })
        if (nm.getNotificationChannel(CH_QUIET) == null)
            nm.createNotificationChannel(NotificationChannel(CH_QUIET, if (ar) "عن ولادك (وGoPlay مفتوح)" else "About your children (while GoPlay is open)",
                NotificationManager.IMPORTANCE_LOW))
    }

    fun show(c: Context, id: String, title: String, text: String, alert: Boolean) {
        val nm = c.getSystemService(NotificationManager::class.java)
        channels(c, nm)
        val open = c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
            PendingIntent.getActivity(c, 2, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val inApp = foreground
        val n = Notification.Builder(c, if (inApp) CH_QUIET else CH)
            .setSmallIcon(com.goplay.lock.R.drawable.ic_stat_goplay)
            .setColor(if (alert) 0xFFE5484D.toInt() else BRAND)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setShowWhen(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(if (alert) Notification.CATEGORY_ALARM else Notification.CATEGORY_MESSAGE)
            .apply { if (open != null) setContentIntent(open) }
            .build()
        runCatching { nm.notify(id.hashCode(), n) }
        if (inApp) ring(c)
    }

    /** The phone's own notification sound and a short buzz (only while GoPlay is on the screen). */
    private fun ring(c: Context) {
        runCatching { RingtoneManager.getRingtone(c, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))?.play() }
        runCatching {
            val v = c.getSystemService(Vibrator::class.java)
            if (Build.VERSION.SDK_INT >= 26) v?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 200, 100, 200), -1))
            else @Suppress("DEPRECATION") v?.vibrate(longArrayOf(0, 200, 100, 200), -1)
        }
    }
}
