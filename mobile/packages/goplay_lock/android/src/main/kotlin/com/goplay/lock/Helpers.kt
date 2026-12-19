package com.goplay.lock

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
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
        is LockState.Open -> mapOf("state" to "OPEN", "minutesLeft" to (if (s.minutesLeft == Int.MAX_VALUE) null else s.minutesLeft), "until" to s.untilMs)
        is LockState.TimeUp -> mapOf("state" to "TIME_UP", "canEarn" to s.canEarn)
        is LockState.Schedule -> mapOf("state" to "SCHEDULE", "name" to s.name, "until" to s.endsAtMs)
        is LockState.Manual -> mapOf("state" to "MANUAL", "until" to s.untilMs)
    } + mapOf(
        "usedMin" to usedMin,
        "childName" to policy?.childName, "character" to policy?.character,
        "kidsCallMe" to policy?.kidsCallMe, "parentPhone" to policy?.parentPhone,
        // for the child's Hub / My time (GoPlay): today's limit, with earned and bonus minutes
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
    /**
     * Call / Emergency (BR-07). From the wall GoPlay has no screen of its own, and MIUI blocks
     * "open a screen from the background" for normal apps, so the phone app is opened from the
     * accessibility service (Android lets it) and the wall steps aside at once. If the phone app
     * did not come up, the guard checks again after a moment and the wall comes back.
     */
    fun open(c: Context, number: String?) {
        val fromWall = Wall.showing
        val dialer = Apps.dialer(c)
        if (fromWall) Foreground.pkg = dialer ?: "com.android.dialer" // the guard's next check must not put the wall back
        // Start the phone app first, while the wall is still on screen: a visible GoPlay window lets Android open
        // it at once (no "started from the background" delay). The wall steps aside a moment later, so the child
        // never sees the app underneath in between.
        val from: Context = GuardAccessibilityService.instance ?: c
        val dial = Intent(Intent.ACTION_DIAL, Uri.parse("tel:${number ?: ""}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        try {
            from.startActivity(Intent(dial).apply { if (dialer != null) setPackage(dialer) }) // straight to the phone app
            Log.i(GuardService.TAG, "dialer opened (from wall: $fromWall)")
        } catch (e: Exception) {
            try { from.startActivity(dial) } catch (e2: Exception) { Log.w(GuardService.TAG, "no phone app on this device", e2) }
        }
        val main = android.os.Handler(android.os.Looper.getMainLooper())
        if (fromWall) {
            main.postDelayed({ Wall.hide() }, 120)
            main.postDelayed({ GuardService.kick(c) }, 2500)
        }
    }
}

object Notifs {
    const val GUARD_ID = 7
    private const val CH_GUARD = "goplay_guard"
    private const val BRAND = 0xFF2F80ED.toInt()

    /**
     * The GoPlay look for every notification: the GoPlay mark as the small icon, the brand blue,
     * and the child's own hero (the one they picked) as the big picture.
     */
    fun styled(c: Context, b: Notification.Builder): Notification.Builder {
        b.setSmallIcon(R.drawable.ic_stat_goplay).setColor(BRAND)
        hero(c)?.let { b.setLargeIcon(it) }
        return b
    }

    @Volatile private var heroCache: Pair<String, android.graphics.Bitmap>? = null

    /** The child's hero picture from the app's own assets (flutter_assets/assets/characters/k1_boy_yellow.png). */
    /** The child's hero; with a [mood] ("sleep", "pause" …) its pose picture when there is one. */
    internal fun hero(c: Context, mood: String? = null): android.graphics.Bitmap? {
        val char = Prefs.get(c).policy()?.character ?: return null
        val key = if (mood == null) char else "${char}_$mood"
        heroCache?.let { if (it.first == key) return it.second }
        val pose = if (mood == null) null else runCatching {
            c.assets.open("flutter_assets/assets/characters/poses/$key.webp").use { android.graphics.BitmapFactory.decodeStream(it) }
        }.getOrNull()
        return (pose ?: runCatching {
            c.assets.open("flutter_assets/assets/characters/$char.png").use {
                val opts = android.graphics.BitmapFactory.Options().apply { inSampleSize = 2 } // ~240 px is plenty
                android.graphics.BitmapFactory.decodeStream(it, null, opts)
            }
        }.getOrNull())?.also { heroCache = key to it }
    }

    fun guard(c: Context): Notification {
        val nm = c.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CH_GUARD) == null)
            nm.createNotificationChannel(NotificationChannel(CH_GUARD, if (Prefs.get(c).ar()) "حماية GoPlay" else "GoPlay protection", NotificationManager.IMPORTANCE_LOW))
        return Notification.Builder(c, CH_GUARD)
            .setSmallIcon(R.drawable.ic_stat_goplay)
            .setColor(BRAND)
            .setContentTitle(if (Prefs.get(c).ar()) "GoPlay بيحمي التليفون ده" else "GoPlay is protecting this phone")
            .setOngoing(true)
            .build()
    }
}

/** After a restart, an update, or when the phone closed GoPlay: start the guard again (the policy is still saved). */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action !in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, KeepAlive.ACTION)) return
        if (!Prefs.get(c).isActive()) return // not a child's phone, or disconnected: no next alarm either
        if (GuardService.instance == null) {
            Log.i(GuardService.TAG, "${i.action}: starting guard")
            runCatching { GuardService.start(c) }.onFailure { Log.w(GuardService.TAG, "guard not started: ${it.message}") }
        }
        KeepAlive.next(c)
    }
}

/**
 * GoPlay keeps working when the child closes it. Android restarts the guard by itself on most phones; this alarm
 * is the second way: every 2 minutes (only while the phone is awake, so it costs no battery) "is the guard running?".
 * Only "Force stop" in Settings ends it, and Android switches that button off while GoPlay is a device admin.
 */
object KeepAlive {
    const val ACTION = "com.goplay.lock.KEEP_ALIVE"

    fun next(c: Context, inMs: Long = 120_000) {
        val i = PendingIntent.getBroadcast(c, 3, Intent(c, BootReceiver::class.java).setAction(ACTION),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        runCatching { c.getSystemService(AlarmManager::class.java).set(AlarmManager.ELAPSED_REALTIME, SystemClock.elapsedRealtime() + inMs, i) }
    }
}
