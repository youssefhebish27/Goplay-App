package com.goplay.lock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import java.time.Instant
import java.time.format.DateTimeFormatter

/**
 * C-04b Time warning (BR-30): a heads-up notification 5 and 1 minutes before the phone locks —
 * before the daily time runs out, and before a schedule (Bedtime) starts. Each warning is sent
 * once: the key remembers the day, the kind and the minutes allowed (Add time → new warnings).
 * Called by GuardService after every decision.
 */
object Warnings {
    private const val CH = "goplay_warnings"
    private const val ID = 8
    private val HM = DateTimeFormatter.ofPattern("HH:mm")

    fun check(c: Context, p: Policy, state: LockState, nowMs: Long) {
        val sp = c.getSharedPreferences("goplay_warnings", Context.MODE_PRIVATE)
        val today = CairoDay.of(nowMs)
        if (sp.getString("day", null) != today) sp.edit().clear().putString("day", today).apply()
        val now = Instant.ofEpochMilli(nowMs).atZone(PolicyEngine.CAIRO)

        // 1. the daily time is almost used up
        if (state is LockState.Open && state.minutesLeft in 1..5) {
            val at = if (state.minutesLeft <= 1) 1 else 5
            val allowed = p.todayLimitMin + p.earnedMin + p.bonusMin
            val key = "time_${allowed}_$at"
            if (!sp.getBoolean(key, false)) {
                sp.edit().putBoolean(key, true).apply()
                val rests = now.plusMinutes(state.minutesLeft.toLong()).format(HM)
                show(c, if (at == 1) "⏳ 1 minute left!" else "⏳ 5 minutes left!",
                    "Finish what you're doing — your phone rests at $rests.")
            }
        }

        // 2. a schedule (Bedtime, School) starts soon
        if (state is LockState.Open) for (s in p.schedules) {
            if (s.pausedToday || now.dayOfWeek.name.take(3) !in s.days) continue
            val start = now.with(s.start)
            val min = java.time.Duration.between(now, start).toMinutes() + 1 // 4m10s → "5 minutes"
            if (!start.isAfter(now) || min > 5) continue
            val at = if (min <= 1) 1 else 5
            val key = "sch_${s.name}_${s.start}_$at"
            if (sp.getBoolean(key, false)) continue
            sp.edit().putBoolean(key, true).apply()
            val moon = if (s.name.contains("bed", true) || s.name.contains("sleep", true)) "🌙" else "⏰"
            show(c, "$moon ${s.name} in ${if (at == 1) "1 minute" else "5 minutes"}",
                "Your phone rests at ${s.start.format(HM)}. Time to finish up!")
        }
    }

    private fun show(c: Context, title: String, text: String) {
        val nm = c.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CH) == null)
            nm.createNotificationChannel(NotificationChannel(CH, "Time warnings", NotificationManager.IMPORTANCE_HIGH))
        val open = c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
            PendingIntent.getActivity(c, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val n = Notification.Builder(c, CH)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .apply { if (open != null) setContentIntent(open) }
            .build()
        runCatching { nm.notify(ID, n) } // no notification permission → nothing, the lock still works
    }
}
