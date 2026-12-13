package com.goplay.lock

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.SystemClock
import android.telecom.TelecomManager
import android.util.Log
import android.view.accessibility.AccessibilityEvent

/** The eyes: Android tells us every time a new app comes to the front. */
class GuardAccessibilityService : AccessibilityService() {

    override fun onServiceConnected() {
        instance = this
        Log.i(GuardService.TAG, "accessibility connected")
        Events.emit(mapOf("type" to "permissions")) // the C-02 row turns Done at once
        GuardService.kick(this)
    }

    override fun onAccessibilityEvent(e: AccessibilityEvent) {
        if (e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = e.packageName?.toString() ?: return
        // the notification shade or quick settings pulled down over the lock: close it at once
        if (pkg == "com.android.systemui" && Wall.showing && LockStateHolder.state.isLocked) {
            performGlobalAction(if (android.os.Build.VERSION.SDK_INT >= 31) 15 /* DISMISS_NOTIFICATION_SHADE */ else GLOBAL_ACTION_BACK)
            return
        }
        if (Apps.isTransient(this, pkg)) return            // notification shade, keyboard, our own wall
        val changed = Foreground.pkg != pkg
        if (changed) Log.d(GuardService.TAG, "front: $pkg")
        Foreground.pkg = pkg

        val state = LockStateHolder.state
        if (state.isLocked && Screen.inUse(this) && !Apps.allowedWhileLocked(this, pkg)) {
            if (pkg != Apps.home(this)) performGlobalAction(GLOBAL_ACTION_HOME) // leave the app (stops videos, games)
            Wall.show(this, state)
        }
        // Check again only when a different app came to the front: one app can send many window events.
        if (changed) GuardService.kick(this)
    }

    override fun onInterrupt() {}

    override fun onUnbind(intent: Intent?): Boolean {
        Log.w(GuardService.TAG, "accessibility turned off")
        Wall.hide()
        instance = null
        return super.onUnbind(intent)
    }

    companion object {
        @Volatile var instance: GuardAccessibilityService? = null
    }
}

object Foreground {
    @Volatile var pkg: String? = null
}

object Apps {
    // Calls and emergency always work (BR-07).
    private val always = setOf(
        "com.android.phone", "com.android.server.telecom", "com.android.incallui", "com.samsung.android.incallui",
        "com.android.emergency", "com.google.android.dialer", "com.samsung.android.dialer", "com.android.dialer",
    )
    // Windows that sit on top for a moment; they don't change "the app in front".
    private val transient = setOf("com.android.systemui", "android")

    @Volatile private var homePkg: String? = null
    @Volatile private var dialerPkg: String? = null
    @Volatile private var dialerAt = 0L

    /** The phone app. Asked from Android at most once a minute (it almost never changes). */
    fun dialer(c: Context): String? {
        val now = SystemClock.elapsedRealtime()
        if (dialerAt == 0L || now - dialerAt > 60_000) {
            dialerPkg = try { c.getSystemService(TelecomManager::class.java)?.defaultDialerPackage } catch (e: Exception) { null }
            dialerAt = now
        }
        return dialerPkg
    }

    fun home(c: Context): String? = homePkg ?: c.packageManager
        .resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), PackageManager.MATCH_DEFAULT_ONLY)
        ?.activityInfo?.packageName?.also { homePkg = it }

    /** Not counted as screen time (BR-03). */
    fun isExempt(c: Context, pkg: String?) = pkg == c.packageName || pkg == dialer(c) || pkg in always

    /** May stay open while the phone is locked: GoPlay, calls, emergency. */
    fun allowedWhileLocked(c: Context, pkg: String?) = isExempt(c, pkg)

    fun isTransient(c: Context, pkg: String) =
        pkg in transient || pkg.contains("inputmethod") || pkg.contains("keyboard") ||
            (pkg == c.packageName && Wall.showing)
}
