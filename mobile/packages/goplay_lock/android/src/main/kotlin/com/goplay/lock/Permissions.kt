package com.goplay.lock

import android.app.AppOpsManager
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.ContentObserver
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.Settings

/** Screen C-02: is each permission on? If not, open the right Settings page. */
object Permissions {
    /**
     * The parent removed this phone: GoPlay lets go of the controls it can switch off itself
     * (device admin, its accessibility service), so the phone is free and a new pairing asks again.
     * Usage access, overlay and battery stay as the child set them (only Settings can change those).
     */
    fun release(c: Context) {
        runCatching {
            val dpm = c.getSystemService(DevicePolicyManager::class.java)
            val admin = ComponentName(c, AdminReceiver::class.java)
            if (dpm.isAdminActive(admin)) dpm.removeActiveAdmin(admin)
        }
        runCatching { GuardAccessibilityService.instance?.disableSelf() }
    }

    private val main = Handler(Looper.getMainLooper())
    private var listener: (() -> Unit)? = null
    private val tell = Runnable { listener?.invoke() }

    /** Something was switched in Settings: look now, and once more a little later (some phones save it late). */
    fun changed() {
        for (ms in longArrayOf(200, 2_000)) main.postDelayed(tell, ms)
    }

    /**
     * Android tells us the moment a permission is switched on or off in Settings, also when GoPlay is closed
     * (the guard keeps the process running): [onChange] sends it to the parent at once. Called once per process.
     */
    fun watch(c: Context, onChange: () -> Unit) {
        listener = onChange
        val ops = c.getSystemService(AppOpsManager::class.java)
        for (op in listOf(AppOpsManager.OPSTR_GET_USAGE_STATS, AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, "android:post_notification"))
            runCatching { ops.startWatchingMode(op, c.packageName) { _, _ -> changed() } }
        runCatching {
            c.contentResolver.registerContentObserver(
                Settings.Secure.getUriFor(Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES), false,
                object : ContentObserver(main) { override fun onChange(self: Boolean) = changed() },
            )
        }
    }

    fun status(c: Context): Map<String, Boolean> = mapOf(
        "accessibility" to accessibility(c),
        "usage" to usage(c),
        "overlay" to Settings.canDrawOverlays(c),
        "battery" to c.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(c.packageName),
        "notifications" to c.getSystemService(android.app.NotificationManager::class.java).areNotificationsEnabled(),
        "admin" to c.getSystemService(DevicePolicyManager::class.java).isAdminActive(ComponentName(c, AdminReceiver::class.java)),
        "running" to (GuardService.instance != null),
    )

    private fun usage(c: Context): Boolean {
        val ops = c.getSystemService(AppOpsManager::class.java)
        val mode = if (Build.VERSION.SDK_INT >= 29)
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
        else @Suppress("DEPRECATION") ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun accessibility(c: Context): Boolean {
        val on = Settings.Secure.getString(c.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        // the running service is the surest sign; the setting can lag a moment behind on some phones
        return GuardAccessibilityService.instance != null ||
            on.split(':').any { it.equals("${c.packageName}/${GuardAccessibilityService::class.java.name}", true) }
    }

    /**
     * Opens the Settings page for a permission. "…_off" types open the page where it is switched off again
     * (Reset). The device admin page refuses to open as a new task, so it needs the app's own screen.
     */
    fun open(c: Context, type: String, activity: android.app.Activity? = null) {
        val pkg = Uri.parse("package:${c.packageName}")
        val i = when (type) {
            "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, pkg)
            "accessibility" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            "battery" -> @Suppress("BatteryLife") Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkg)
            "battery_off" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            "admin" -> Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN)
                .putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, ComponentName(c, AdminReceiver::class.java))
                .putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "GoPlay needs this so it can't be removed without the parent.")
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, c.packageName)
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg)
        }
        try {
            if (activity != null) activity.startActivity(i)
            else c.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            c.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }
}
