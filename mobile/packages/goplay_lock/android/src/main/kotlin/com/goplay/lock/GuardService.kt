package com.goplay.lock

import android.app.Activity
import android.app.Application
import android.app.KeyguardManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log

/**
 * The guard. Every 30 s (5 s near the end), and right away when an app opens or a new
 * policy arrives, it asks: "should this phone be locked now?" and puts the wall up or down.
 */
class GuardService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private var lastTick = 0L
    // What was true since the last tick: was the time counted, and which app was in front?
    // A tick comes on every change (an app opens, the screen goes on or off, the phone is unlocked),
    // so the time between two ticks belongs to the app that was in front at the first one.
    private var counting = false
        set(v) {
            val flipped = v != field
            field = v
            countingNow = v
            if (flipped) onCounting?.invoke() // the parent's timer starts and stops with the child's, not up to 30 s later
        }
    private var countingPkg: String? = null

    private val screenEvents = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) = kick(c)
    }

    private val loop = object : Runnable {
        override fun run() {
            tick()
            val left = LockStateHolder.minutesLeft()
            var next = if (left in 0..1) 5_000L else 30_000L
            // A timed lock (Lock now 30/60 min, a schedule) opens on time, not up to 30 s late.
            val until = when (val s = LockStateHolder.state) {
                is LockState.Manual -> s.untilMs
                is LockState.Schedule -> s.endsAtMs
                is LockState.Open -> s.untilMs // opened during Bedtime: locks again on time too
                else -> null
            }
            if (until != null) next = next.coerceAtMost((until - TrustedClock.now(Prefs.get(this@GuardService)) + 500).coerceAtLeast(500))
            main.postDelayed(this, next)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        val n = Notifs.guard(this)
        if (Build.VERSION.SDK_INT >= 34) startForeground(Notifs.GUARD_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        else startForeground(Notifs.GUARD_ID, n)
        lastTick = SystemClock.elapsedRealtime()
        registerReceiver(screenEvents, IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON); addAction(Intent.ACTION_SCREEN_OFF); addAction(Intent.ACTION_USER_PRESENT)
        })
        KeepAlive.next(this)
        LockEngine.get(this) // warm the lock screen now, so it shows at once later
        main.post(loop)
        Log.i(TAG, "guard started")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int) = START_STICKY // Android restarts us if killed

    /** The child swiped GoPlay away: some phones close everything with it, so ask to be started again in a second. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        if (Prefs.get(this).isActive()) KeepAlive.next(this, 1_000)
        super.onTaskRemoved(rootIntent)
    }

    fun tick() {
        val prefs = Prefs.get(this)
        val saved = prefs.policy() ?: return
        val now = TrustedClock.now(prefs)
        val date = CairoDay.of(now)
        val policy = saved.forDay(date) // past midnight: the new day's limit at once, also with no internet
        val el = SystemClock.elapsedRealtime()
        val delta = (el - lastTick).coerceIn(0, 60_000)
        lastTick = el

        // Count screen time: screen on + unlocked + not GoPlay / calls (BR-03), and not while locked.
        // The time since the last tick is counted by what was true then, for the app that was in front then.
        // A GoPlay screen is really open → GoPlay is in front, whatever the window events said last.
        var fg = Foreground.pkg
        // "GoPlay in front" for more than 5 s while no GoPlay screen is really open → the real app
        if (OwnScreen.open) fg = packageName
        else if (fg == packageName && !Wall.showing && el - Foreground.at > 5_000) {
            Foreground.lastResumed(this)?.takeIf { it != fg && !Apps.isTransient(this, it) }?.let {
                Log.i(TAG, "front was GoPlay, really: $it")
                Foreground.pkg = it; fg = it
            }
        }
        // The guard just started and no app was opened since: ask Android which app is in front
        if (fg == null) Foreground.lastResumed(this)?.takeIf { !Apps.isTransient(this, it) }?.let { Foreground.pkg = it; fg = it }
        if (counting && delta > 0) prefs.addUsedMs(date, countingPkg, delta)

        val local = (prefs.usedMs(date) / 60_000).toInt()
        val usedMin = maxOf(local, policy.usedMinServer)
        val state = PolicyEngine.decide(policy, now, usedMin)
        val was = LockStateHolder.state
        LockStateHolder.update(this, state, policy, usedMin)
        countingPkg = fg
        counting = !state.isLocked && Screen.inUse(this) && !Apps.isExempt(this, fg)
        Warnings.check(this, policy, state, now) // C-04b: 5 and 1 minutes before a lock

        // The lock ended by itself (timer or schedule) while the lock screen was up → back to GoPlay.
        if (was.isLocked && !state.isLocked && Wall.showing) { Wall.openApp(this, null); return }

        // The phone's own lock screen (keyguard) stays usable: the wall goes up once it is unlocked.
        if (state.isLocked && Screen.inUse(this) && !Apps.allowedWhileLocked(this, fg)) Wall.show(this, state)
        else Wall.hide()
    }

    override fun onDestroy() {
        main.removeCallbacks(loop)
        counting = false
        runCatching { unregisterReceiver(screenEvents) }
        instance = null
        Wall.hide()
        Log.i(TAG, "guard stopped")
        super.onDestroy()
    }

    companion object {
        const val TAG = "GoPlayLock"
        @Volatile var instance: GuardService? = null

        /** The time is being counted right now (screen on, unlocked, a counted app in front, not locked). */
        @Volatile var countingNow = false; private set

        /** Called on the main thread when [countingNow] changes: the app tells the server at once. */
        @Volatile var onCounting: (() -> Unit)? = null

        fun start(c: Context) {
            val i = Intent(c, GuardService::class.java)
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
        }

        /** "Check again now." */
        fun kick(c: Context) {
            val g = instance
            if (g != null) {
                // restart the loop so a new "until" (Lock now, schedule) gets its own timer
                g.main.removeCallbacks(g.loop); g.main.post(g.loop)
            }
            else if (Prefs.get(c).isActive()) start(c)
        }

        fun stop(c: Context) = c.stopService(Intent(c, GuardService::class.java))
    }
}

/**
 * Is one of GoPlay's own screens open? Android tells the app itself, so it is always right,
 * even when a window event was missed or the guard just started again.
 */
object OwnScreen : Application.ActivityLifecycleCallbacks {
    private var front: Activity? = null // set on pause to null, so it never keeps a closed screen

    /** Not in split screen: there the other half is the app being used, and it must be counted and locked. */
    val open get() = front?.let { !it.isInMultiWindowMode } == true

    /** Once, when the app's process starts. */
    fun watch(app: Application) = app.registerActivityLifecycleCallbacks(this)

    private fun set(a: Activity?, c: Activity) { front = a; if (GuardService.instance != null) GuardService.kick(c) }
    override fun onActivityResumed(a: Activity) = set(a, a)
    override fun onActivityPaused(a: Activity) { if (front === a) set(null, a) }
    override fun onActivityCreated(a: Activity, b: Bundle?) {}
    override fun onActivityStarted(a: Activity) {}
    override fun onActivityStopped(a: Activity) {}
    override fun onActivitySaveInstanceState(a: Activity, b: Bundle) {}
    override fun onActivityDestroyed(a: Activity) {}
}

object Screen {
    fun on(c: Context) = c.getSystemService(PowerManager::class.java).isInteractive
    fun inUse(c: Context) = on(c) && !c.getSystemService(KeyguardManager::class.java).isKeyguardLocked
}
