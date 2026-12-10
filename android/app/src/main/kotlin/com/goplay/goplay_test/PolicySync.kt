package com.goplay.goplay_test

import android.content.Context
import android.util.Log
import com.goplay.lock.CairoDay
import com.goplay.lock.GuardService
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

    private fun syncOnce(ctx: Context) {
        val prefs = Prefs.get(ctx)
        if (!prefs.isActive()) return
        val token = prefs.token()?.takeIf { it.isNotEmpty() } ?: return
        val api = prefs.apiUrl()?.takeIf { it.isNotEmpty() } ?: return // test mode: no server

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
