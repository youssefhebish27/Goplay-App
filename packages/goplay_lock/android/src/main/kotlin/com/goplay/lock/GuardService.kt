package com.goplay.lock

import android.app.KeyguardManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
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

    private val loop = object : Runnable {
        override fun run() {
            tick()
            val left = LockStateHolder.minutesLeft()
            var next = if (left in 0..1) 5_000L else 30_000L
            // A timed lock (Lock now 30/60 min, a schedule) opens on time, not up to 30 s late.
            val until = when (val s = LockStateHolder.state) {
                is LockState.Manual -> s.untilMs
                is LockState.Schedule -> s.endsAtMs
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
        LockEngine.get(this) // warm the lock screen now, so it shows at once later
        main.post(loop)
        Log.i(TAG, "guard started")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int) = START_STICKY // Android restarts us if killed

    fun tick() {
        val prefs = Prefs.get(this)
        val policy = prefs.policy() ?: return
        val now = TrustedClock.now(prefs)
        val date = CairoDay.of(now)
        val el = SystemClock.elapsedRealtime()
        val delta = (el - lastTick).coerceIn(0, 60_000)
        lastTick = el

        // Count screen time: screen on + unlocked + not GoPlay / calls (BR-03), and not while locked.
        val fg = Foreground.pkg
        if (!LockStateHolder.state.isLocked && Screen.inUse(this) && !Apps.isExempt(this, fg)) prefs.addUsedMs(date, delta)

        val local = (prefs.usedMs(date) / 60_000).toInt()
        val usedMin = maxOf(local, if (policy.date == date) policy.usedMinServer else 0)
        val state = PolicyEngine.decide(policy, now, usedMin)
        val was = LockStateHolder.state
        LockStateHolder.update(this, state, policy, usedMin)
        Warnings.check(this, policy, state, now) // C-04b: 5 and 1 minutes before a lock

        // The lock ended by itself (timer or schedule) while the lock screen was up → back to GoPlay.
        if (was.isLocked && !state.isLocked && Wall.showing) { Wall.openApp(this, null); return }

        // The phone's own lock screen (keyguard) stays usable: the wall goes up once it is unlocked.
        if (state.isLocked && Screen.inUse(this) && !Apps.allowedWhileLocked(this, fg)) Wall.show(this, state)
        else Wall.hide()
    }

    override fun onDestroy() {
        main.removeCallbacks(loop)
        instance = null
        Wall.hide()
        Log.i(TAG, "guard stopped")
        super.onDestroy()
    }

    companion object {
        const val TAG = "GoPlayLock"
        @Volatile var instance: GuardService? = null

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

object Screen {
    fun on(c: Context) = c.getSystemService(PowerManager::class.java).isInteractive
    fun inUse(c: Context) = on(c) && !c.getSystemService(KeyguardManager::class.java).isKeyguardLocked
}
