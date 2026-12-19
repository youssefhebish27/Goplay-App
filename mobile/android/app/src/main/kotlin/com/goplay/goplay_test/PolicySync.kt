package com.goplay.goplay_test

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.os.PowerManager
import android.util.Log
import com.goplay.lock.CairoDay
import com.goplay.lock.Events
import com.goplay.lock.GuardService
import com.goplay.lock.Notifs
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
    private const val EVERY_SEC = 10L // the backup check; the live connection brings changes in about a second
    private const val TAG = "PolicySync"
    private val loop = Executors.newSingleThreadScheduledExecutor() // the policy only: a lock never waits
    private val side = Executors.newSingleThreadExecutor() // time used, the 7-day report, the protection check
    private val sideBusy = java.util.concurrent.atomic.AtomicBoolean(false) // a slow network: skip, never pile up
    @Volatile private var started = false
    private const val USAGE_EVERY = 3 // × 10 s = every 30 s, so the parent sees time used almost live
    private var ticks = 0
    private var lastSent = ""  // "date:minutes" already sent, so nothing is sent twice
    private var lastDate = ""  // after midnight, yesterday's final number is sent once more
    private var lastProtection = "" // the permissions GoPlay needs, as last told to the server
    // "battery" is asked once in setup; MIUI switches it off again by itself and the lock still works, so no alarm for it
    private val REQUIRED = listOf("accessibility", "usage", "overlay", "notifications", "admin")

    fun start(c: Context) {
        if (started) return
        started = true
        val ctx = c.applicationContext
        loop.scheduleWithFixedDelay({ runCatching { syncOnce(ctx, periodic = true) }.onFailure { Log.w(TAG, "sync: ${it.message}") } },
            1, EVERY_SEC, TimeUnit.SECONDS)
        GuardService.onCounting = { now(ctx, "usage") { api, token -> sendUsage(ctx, Prefs.get(ctx), api, token) } }
        Permissions.watch(ctx) { now(ctx, "protection") { api, token -> checkProtection(ctx, api, token) } }
        Thread({ listen(ctx) }, "goplay-live").apply { isDaemon = true }.start()
    }

    /**
     * Tell the server now, not at the next check: the child started or stopped (screen off, GoPlay opened, a lock),
     * or switched a permission in Settings. The phone may fall asleep right after the screen goes off, so it is
     * kept awake for this one request.
     */
    private fun now(ctx: Context, what: String, send: (api: String, token: String) -> Unit) {
        val prefs = Prefs.get(ctx)
        val token = prefs.token()?.takeIf { it.isNotEmpty() && prefs.isActive() } ?: return
        val api = prefs.apiUrl()?.takeIf { it.isNotEmpty() } ?: return
        val awake = ctx.getSystemService(PowerManager::class.java).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "goplay:$what")
        awake.setReferenceCounted(false)
        runCatching { awake.acquire(10_000) }
        side.execute {
            try { runCatching { send(api, token) }.onFailure { Log.w(TAG, "$what: ${it.message}") } }
            finally { runCatching { awake.release() } }
        }
    }

    /** Read the policy now (on the sync thread, so two syncs never run at once). */
    fun syncNow(c: Context) {
        loop.execute { runCatching { syncOnce(c.applicationContext) }.onFailure { Log.w(TAG, "sync: ${it.message}") } }
    }

    /**
     * The live connection: GET /live stays open and the server writes "event: policy" the moment the
     * parent locks, unlocks, changes a rule or the hero, or disconnects this phone → read the policy at once.
     * Dropped (Wi-Fi, server restart) → try again after 3 s; the 10 s check above covers the gap.
     */
    private fun listen(ctx: Context) {
        while (true) {
            val prefs = Prefs.get(ctx)
            val token = prefs.token()?.takeIf { it.isNotEmpty() && prefs.isActive() }
            val api = prefs.apiUrl()?.takeIf { it.isNotEmpty() }
            if (token == null || api == null) { Thread.sleep(5000); continue }
            try {
                val conn = (URL("$api/live").openConnection() as HttpURLConnection).apply {
                    connectTimeout = 8000
                    readTimeout = 60_000 // the server pings every 20 s
                    setRequestProperty("Authorization", "Bearer $token")
                    setRequestProperty("Accept", "text/event-stream")
                }
                try {
                    when (conn.responseCode) {
                        200 -> {
                            Log.i(TAG, "live: connected")
                            syncNow(ctx) // anything missed while we were away
                            conn.inputStream.bufferedReader().use { r ->
                                while (true) {
                                    val line = r.readLine() ?: break
                                    if (line.startsWith("event: ")) when (line.removePrefix("event: ").trim()) {
                                        "policy" -> syncNow(ctx)
                                        "changed" -> loop.execute { Events.emit(mapOf("type" to "changed")) } // after that sync
                                    }
                                    if (prefs.token() != token) break // unpaired or paired again: start over
                                }
                            }
                        }
                        401 -> syncNow(ctx) // unpaired: the sync stops the guard and forgets the link
                    }
                } finally {
                    conn.disconnect()
                }
            } catch (e: Exception) {
                Log.w(TAG, "live: ${e.message}")
            }
            Thread.sleep(3000)
        }
    }

    /**
     * The request is finished: read the rest of the answer and give the connection back, so the next request
     * (a lock!) goes out at once. disconnect() would close it, and opening a new secure one takes 0.2–0.5 s on
     * an old phone. Android closes it by itself after 5 quiet minutes.
     */
    private fun done(conn: HttpURLConnection) {
        val ok = runCatching { (conn.errorStream ?: conn.inputStream).use { it.readBytes() } }.isSuccess
        if (!ok) conn.disconnect()
    }

    /** POST /child/usage {date, usedMin}: the minutes the guard counted today (and yesterday's last number). */
    private fun sendUsage(ctx: Context, prefs: Prefs, api: String, token: String) {
        val today = CairoDay.of(TrustedClock.now(prefs))
        val days = if (lastDate.isNotEmpty() && lastDate != today) listOf(lastDate, today) else listOf(today)
        lastDate = today
        val inUse = GuardService.countingNow // the guard's own answer: the parent's timer runs only while this phone counts
        for (date in days) {
            val min = (prefs.usedMs(date) / 60_000).toInt()
            if ("$date:$min:$inUse" == lastSent && !inUse) continue
            val conn = (URL("$api/child/usage").openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                doOutput = true
                connectTimeout = 8000
                readTimeout = 8000
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Content-Type", "application/json")
            }
            try {
                conn.outputStream.use {
                    val body = JSONObject().put("date", date).put("usedMin", min).put("inUse", inUse && date == today)
                        .put("apps", UsageReport.lockApps(ctx, date)) // where those minutes went (same count)
                    it.write(body.toString().toByteArray())
                }
                if (conn.responseCode == 200) lastSent = "$date:$min:$inUse"
            } finally {
                done(conn)
            }
        }
    }

    /**
     * Every 30 s and the moment one changes, even with GoPlay closed: are the required permissions still on?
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
            done(conn)
        }
        val nm = ctx.getSystemService(NotificationManager::class.java)
        val ar = com.goplay.lock.Prefs.get(ctx).ar()
        if (REQUIRED.all { st[it] == true }) { nm.cancel(PROTECTION_ID); return }
        Log.i(TAG, "protection off: $now")
        if (nm.getNotificationChannel(CH_PROTECTION) == null)
            nm.createNotificationChannel(NotificationChannel(CH_PROTECTION, if (ar) "حماية GoPlay" else "GoPlay protection", NotificationManager.IMPORTANCE_HIGH))
        val open = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)?.let {
            PendingIntent.getActivity(ctx, 1, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val n = Notifs.styled(ctx, Notification.Builder(ctx, CH_PROTECTION))
            .setContentTitle(if (ar) "🛡️ GoPlay محتاجك" else "🛡️ GoPlay needs you")
            .setContentText(if (ar) "في إعداد اتقفل. دوس عشان تشغّله تاني." else "A setting was turned off. Tap to turn it on again.")
            .setOngoing(true)
            .apply { if (open != null) setContentIntent(open) }
            .build()
        runCatching { nm.notify(PROTECTION_ID, n) }
    }

    private const val REPORT_EVERY = 30 // × 10 s = every 5 minutes (and 10 s after start)

    /** POST /child/usage-report: the last 7 days and the top apps, from Android's own records (UsageReport). */
    private fun sendReport(ctx: Context, api: String, token: String) {
        val sp = ctx.getSharedPreferences("goplay_test", Context.MODE_PRIVATE)
        val sent = sp.getStringSet("iconsSent", emptySet()) ?: emptySet()
        val (body, nowSent) = UsageReport.build(ctx, sent) ?: return
        val conn = (URL("$api/child/usage-report").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = 8000
            readTimeout = 15000
            setRequestProperty("Authorization", "Bearer $token")
            setRequestProperty("Content-Type", "application/json")
        }
        try {
            conn.outputStream.use { it.write(body.toString().toByteArray()) }
            if (conn.responseCode == 200) sp.edit().putStringSet("iconsSent", HashSet(nowSent)).apply()
            else Log.w(TAG, "report: HTTP ${conn.responseCode}")
        } finally {
            done(conn)
        }
    }

    private const val CH_PROTECTION = "goplay_protection"
    private const val PROTECTION_ID = 9

    /** [periodic]: the 10 s check also sends the time used (on the side thread); a live "policy" event only reads the policy. */
    private fun syncOnce(ctx: Context, periodic: Boolean = false) {
        val prefs = Prefs.get(ctx)
        if (!prefs.isActive()) return
        val token = prefs.token()?.takeIf { it.isNotEmpty() } ?: return
        val api = prefs.apiUrl()?.takeIf { it.isNotEmpty() } ?: return // test mode: no server

        if (periodic && sideBusy.compareAndSet(false, true)) {
            // On their own thread: a slow report (or a slow network) never holds back a lock or unlock.
            val t = ticks++
            side.execute {
              try {
                if (t % USAGE_EVERY == 0) runCatching { checkProtection(ctx, api, token) }.onFailure { Log.w(TAG, "protection: ${it.message}") }
                if (t % USAGE_EVERY == 0) runCatching { sendUsage(ctx, prefs, api, token) }.onFailure { Log.w(TAG, "usage: ${it.message}") }
                if (t % REPORT_EVERY == 1) runCatching { sendReport(ctx, api, token) }.onFailure { Log.w(TAG, "report: ${it.message}") }
              } finally {
                sideBusy.set(false)
              }
            }
        }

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
                    if (old?.optJSONObject("child")?.optString("character") != data.optJSONObject("child")?.optString("character")) {
                        GuardService.kick(ctx) // the guard re-reads the policy (the hero) first…
                        Events.emit(mapOf("type" to "changed")) // …then the child's screen shows the new hero
                    }
                }
                401 -> {
                    Log.i(TAG, "device revoked: unpaired by the parent")
                    prefs.setActive(false)
                    GuardService.stop(ctx)
                    Wall.hide()
                    com.goplay.lock.Permissions.release(ctx) // admin and accessibility off: the phone is free
                    prefs.clear()
                    ctx.getSharedPreferences("goplay_test", Context.MODE_PRIVATE).edit().remove("pairing").apply()
                    Events.emit(mapOf("type" to "unpaired")) // an open GoPlay goes back to the start at once
                }
                else -> Log.w(TAG, "HTTP ${conn.responseCode}")
            }
        } finally {
            done(conn)
        }
    }
}
