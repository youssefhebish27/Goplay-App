package com.goplay.goplay_test

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.util.Log
import com.goplay.lock.CairoDay
import com.goplay.lock.GuardService
import com.goplay.lock.Permissions
import com.goplay.lock.Prefs
import com.goplay.lock.TrustedClock
import com.goplay.lock.Wall
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

// Copied from goplay-pairing-child (PolicySync.kt): the package and the prefs file name changed, and it
// now also sends the minutes used (POST /child/usage) about once a minute, for the parent's screen time.
/**
 * The phone's link to the server: every few seconds GET /child/policy with the device token.
 * The lock module (goplay_lock) is used as it is: its saved session (token + apiUrl), its Prefs
 * for the policy, and GuardService.kick so it decides again at once (Lock now / Unlock reach the
 * phone in seconds). The same call is the heartbeat and the "Adam's phone got it" ack.
 * 401 DEVICE_REVOKED (the parent unpaired) → stop the guard and forget the pairing.
 */
object PolicySync {
    private const val EVERY_SEC = 5L
    private const val TAG = "PolicySync"
    private val loop = Executors.newSingleThreadScheduledExecutor()
    @Volatile private var started = false
    private const val USAGE_EVERY = 12 // × 5 s = once a minute
    private var ticks = 0
    private var lastSent = ""  // "date:minutes" already sent, so nothing is sent twice
    private var lastDate = ""  // after midnight, yesterday's final number is sent once more
    private var lastProtection = "" // the 4 required permissions as last told to the server
    private val REQUIRED = listOf("accessibility", "usage", "overlay", "battery")

    fun start(c: Context) {
        if (started) return
        started = true
        val ctx = c.applicationContext
        loop.scheduleWithFixedDelay({ runCatching { syncOnce(ctx) }.onFailure { Log.w(TAG, "sync: ${it.message}") } },
            1, EVERY_SEC, TimeUnit.SECONDS)
    }

    /** POST /child/usage {date, usedMin}: the minutes the guard counted today (and yesterday's last number). */
    private fun sendUsage(prefs: Prefs, api: String, token: String) {
        val today = CairoDay.of(TrustedClock.now(prefs))
        val days = if (lastDate.isNotEmpty() && lastDate != today) listOf(lastDate, today) else listOf(today)
        lastDate = today
        for (date in days) {
            val min = (prefs.usedMs(date) / 60_000).toInt()
            if ("$date:$min" == lastSent) continue
            val conn = (URL("$api/child/usage").openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                doOutput = true
                connectTimeout = 8000
                readTimeout = 8000
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Content-Type", "application/json")
            }
            try {
                conn.outputStream.use { it.write(JSONObject().put("date", date).put("usedMin", min).toString().toByteArray()) }
                if (conn.responseCode == 200) lastSent = "$date:$min"
            } finally {
                conn.disconnect()
            }
        }
    }

    /**
     * Once a minute, even with GoPlay closed: are the 4 required permissions still on?
     * A change is sent to the server (the parent gets "Protection is off"), and when one is off
     * the child gets a notification that opens GoPlay → C-02 to turn it on again.
     */
    private fun checkProtection(ctx: Context, api: String, token: String) {
        val st = Permissions.status(ctx)
        val now = REQUIRED.joinToString(",") { "$it=${st[it] == true}" }
        if (now == lastProtection) return
        val body = JSONObject()
        for (k in listOf("accessibility", "usage", "overlay", "battery", "notifications", "admin")) body.put(k, st[k] == true)
        val conn = (URL("$api/child/protection").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = 8000
            readTimeout = 8000
            setRequestProperty("Authorization", "Bearer $token")
            setRequestProperty("Content-Type", "application/json")
        }
        try {
            conn.outputStream.use { it.write(body.toString().toByteArray()) }
            if (conn.responseCode == 200) lastProtection = now
        } finally {
            conn.disconnect()
        }
        val nm = ctx.getSystemService(NotificationManager::class.java)
        if (REQUIRED.all { st[it] == true }) { nm.cancel(PROTECTION_ID); return }
        Log.i(TAG, "protection off: $now")
        if (nm.getNotificationChannel(CH_PROTECTION) == null)
            nm.createNotificationChannel(NotificationChannel(CH_PROTECTION, "GoPlay protection", NotificationManager.IMPORTANCE_HIGH))
        val open = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)?.let {
            PendingIntent.getActivity(ctx, 1, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val n = Notification.Builder(ctx, CH_PROTECTION)
            .setSmallIcon(android.R.drawable.stat_sys_warning)
            .setContentTitle("GoPlay needs you 🛡️")
            .setContentText("A setting was turned off. Tap to turn it on again.")
            .setOngoing(true)
            .apply { if (open != null) setContentIntent(open) }
            .build()
        runCatching { nm.notify(PROTECTION_ID, n) }
    }

    private const val CH_PROTECTION = "goplay_protection"
    private const val PROTECTION_ID = 9

    private fun syncOnce(ctx: Context) {
        val prefs = Prefs.get(ctx)
        if (!prefs.isActive()) return
        val token = prefs.token()?.takeIf { it.isNotEmpty() } ?: return
        val api = prefs.apiUrl()?.takeIf { it.isNotEmpty() } ?: return // test mode: no server

        if (ticks % USAGE_EVERY == 0) runCatching { checkProtection(ctx, api, token) }.onFailure { Log.w(TAG, "protection: ${it.message}") }
        if (ticks++ % USAGE_EVERY == 0) runCatching { sendUsage(prefs, api, token) }.onFailure { Log.w(TAG, "usage: ${it.message}") }

        val conn = (URL("$api/child/policy").openConnection() as HttpURLConnection).apply {
            connectTimeout = 8000
            readTimeout = 8000
            setRequestProperty("Authorization", "Bearer $token")
        }
        try {
            when (conn.responseCode) {
                200 -> {
                    val data = JSONObject(conn.inputStream.bufferedReader().readText()).getJSONObject("data")
                    val old = prefs.policyJson()?.let { runCatching { JSONObject(it) }.getOrNull() }
                    prefs.savePolicy(data.toString(), serverConfirmed = true)
                    // decide again only when something that matters changed (not just serverTime)
                    if (old == null || old.optInt("version") != data.optInt("version") || old.optString("date") != data.optString("date")) {
                        Log.i(TAG, "policy v${data.optInt("version")} manualLock=${data.opt("manualLock")}")
                        GuardService.kick(ctx)
                    }
                }
                401 -> {
                    Log.i(TAG, "device revoked: unpaired by the parent")
                    prefs.setActive(false)
                    GuardService.stop(ctx)
                    Wall.hide()
                    prefs.clear()
                    ctx.getSharedPreferences("goplay_test", Context.MODE_PRIVATE).edit().remove("pairing").apply()
                }
                else -> Log.w(TAG, "HTTP ${conn.responseCode}")
            }
        } finally {
            conn.disconnect()
        }
    }
}
