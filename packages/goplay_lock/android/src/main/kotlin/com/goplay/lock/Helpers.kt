package com.goplay.lock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.EventChannel

/** Shares the latest decision with Flutter and the wall. */
object LockStateHolder {
    @Volatile var state: LockState = LockState.Open(Int.MAX_VALUE); private set
    @Volatile var usedMin: Int = 0; private set
    @Volatile private var policy: Policy? = null

    fun minutesLeft() = (state as? LockState.Open)?.minutesLeft ?: -1

    fun update(c: Context, s: LockState, p: Policy?, used: Int) {
        val changed = s != state || used != usedMin
        state = s; policy = p; usedMin = used
        if (changed) Events.emit(toMap() + ("type" to "state"))
    }

    fun toMap(): Map<String, Any?> = when (val s = state) {
        is LockState.Open -> mapOf("state" to "OPEN", "minutesLeft" to (if (s.minutesLeft == Int.MAX_VALUE) null else s.minutesLeft))
        is LockState.TimeUp -> mapOf("state" to "TIME_UP", "canEarn" to s.canEarn)
        is LockState.Schedule -> mapOf("state" to "SCHEDULE", "name" to s.name, "until" to s.endsAtMs)
        is LockState.Manual -> mapOf("state" to "MANUAL", "until" to s.untilMs)
    } + mapOf(
        "usedMin" to usedMin,
        "childName" to policy?.childName, "character" to policy?.character,
        "kidsCallMe" to policy?.kidsCallMe, "parentPhone" to policy?.parentPhone,
        // for the child's Hub / My time (GoPlay Test): today's limit, with earned and bonus minutes
        "limitMin" to policy?.todayLimitMin,
        "allowedMin" to policy?.let { it.todayLimitMin + it.earnedMin + it.bonusMin },
        "schedules" to policy?.schedules?.map {
            mapOf("name" to it.name, "start" to it.start.toString(), "end" to it.end.toString(), "days" to it.days.toList())
        },
    )
}

/** Sends maps to every listening Dart engine, on the main thread. */
object Events {
    private val sinks = mutableSetOf<EventChannel.EventSink>()
    private val main = Handler(Looper.getMainLooper())
    fun add(s: EventChannel.EventSink) = main.post { sinks += s }
    fun remove(s: EventChannel.EventSink?) = main.post { sinks.remove(s) }
    fun emit(m: Map<String, Any?>) = main.post { sinks.toList().forEach { it.success(m) } }
}

/** Opens the phone app with a number. No CALL_PHONE permission needed. */
object Dialer {
    fun open(c: Context, number: String?) {
        try {
            c.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:${number ?: ""}")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            Log.w(GuardService.TAG, "no phone app on this device", e)
        }
    }
}

object Notifs {
    const val GUARD_ID = 7
    private const val CH_GUARD = "goplay_guard"

    fun guard(c: Context): Notification {
        val nm = c.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CH_GUARD) == null)
            nm.createNotificationChannel(NotificationChannel(CH_GUARD, "GoPlay protection", NotificationManager.IMPORTANCE_LOW))
        return Notification.Builder(c, CH_GUARD)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("GoPlay is protecting this phone")
            .setOngoing(true)
            .build()
    }
}

/** After a restart: start the guard again (the policy is still saved). */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action != Intent.ACTION_BOOT_COMPLETED) return
        if (!Prefs.get(c).isActive()) return
        Log.i(GuardService.TAG, "boot: starting guard")
        GuardService.start(c)
    }
}
