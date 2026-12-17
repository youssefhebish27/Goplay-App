package com.goplay.goplay_test

import android.app.usage.UsageStatsManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.util.Base64
import com.goplay.lock.Apps
import com.goplay.lock.Prefs
import com.goplay.lock.Screen
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * The parent's "Last 7 days" and "Top apps". A day GoPlay was running uses the lock's own count
 * (Prefs.appsMs: the same seconds as the time limit, so the apps add up to "Used today"). Other days
 * (before setup) come from Android's own usage records (Usage access is one of
 * the required permissions, so it works for the days before GoPlay was set up too).
 * Time in GoPlay, calls and the home screen is not counted (same rule as the lock's own count).
 */
object UsageReport {
    private const val DAYS = 7
    private val CAIRO: ZoneId = ZoneId.of("Africa/Cairo")

    // Android event types (numbers, so old and new Android read the same)
    private const val RESUMED = 1 // MOVE_TO_FOREGROUND / ACTIVITY_RESUMED
    private const val PAUSED = 2 // MOVE_TO_BACKGROUND / ACTIVITY_PAUSED
    private const val SCREEN_OFF = 16
    private const val KEYGUARD_SHOWN = 17

    /** { days: [{ date, usedMin, apps: [{ pkg, name, min }] }], icons: [{ pkg, name, icon }] } or null (no access). */
    fun build(ctx: Context, iconsSent: Set<String>): Pair<JSONObject, Set<String>>? {
        val usm = ctx.getSystemService(UsageStatsManager::class.java) ?: return null
        val today = LocalDate.now(CAIRO)
        val from = today.minusDays((DAYS - 1).toLong()).atStartOfDay(CAIRO).toInstant().toEpochMilli()
        val now = System.currentTimeMillis()
        val perDay = HashMap<String, HashMap<String, Long>>() // date → app → ms
        val skip = HashMap<String, Boolean>()
        fun counted(pkg: String) = skip.getOrPut(pkg) {
            !(Apps.isExempt(ctx, pkg) || pkg == Apps.home(ctx) || pkg == "com.android.systemui" || pkg == "android")
        }

        // Adds [a, b) to the app, split at midnight (Cairo)
        fun add(pkg: String, a0: Long, b: Long) {
            if (b <= a0 || !counted(pkg)) return
            var a = a0
            while (a < b) {
                val day = Instant.ofEpochMilli(a).atZone(CAIRO).toLocalDate()
                val end = minOf(b, day.plusDays(1).atStartOfDay(CAIRO).toInstant().toEpochMilli())
                perDay.getOrPut(day.toString()) { HashMap() }.merge(pkg, end - a, Long::plus)
                a = end
            }
        }

        val events = usm.queryEvents(from, now) ?: return null
        val e = android.app.usage.UsageEvents.Event()
        var cur: String? = null
        var start = 0L
        var pausedAt = 0L // the app in front went to the background here, unless it comes right back
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            val pkg = e.packageName ?: continue
            when (e.eventType) {
                RESUMED -> {
                    if (cur == pkg) { pausedAt = 0; continue } // another screen of the same app
                    cur?.let { add(it, start, if (pausedAt > 0) pausedAt else e.timeStamp) }
                    cur = pkg; start = e.timeStamp; pausedAt = 0
                }
                PAUSED -> if (cur == pkg) pausedAt = e.timeStamp
                SCREEN_OFF, KEYGUARD_SHOWN -> {
                    cur?.let { add(it, start, if (pausedAt > 0) pausedAt else e.timeStamp) }
                    cur = null; pausedAt = 0
                }
            }
        }
        // still open now
        cur?.let { if (pausedAt > 0) add(it, start, pausedAt) else if (Screen.inUse(ctx)) add(it, start, now) }

        fun name(pkg: String) = appName(ctx, pkg)

        val prefs = Prefs.get(ctx)
        val days = JSONArray()
        val shown = LinkedHashSet<String>()
        for (i in DAYS - 1 downTo 0) {
            val date = today.minusDays(i.toLong()).toString()
            val apps = prefs.appsMs(date).filterKeys { it != "?" }.takeIf { it.isNotEmpty() } ?: perDay[date] ?: HashMap()
            val list = JSONArray()
            apps.entries.sortedByDescending { it.value }.take(10).forEach { (pkg, ms) ->
                val min = (ms / 60_000).toInt()
                if (min > 0) { list.put(JSONObject().put("pkg", pkg).put("name", name(pkg)).put("min", min)); shown += pkg }
            }
            days.put(JSONObject().put("date", date).put("usedMin", (apps.values.sum() / 60_000).toInt().coerceAtMost(1440)).put("apps", list))
        }

        // icons: once per app (the server keeps them)
        val icons = JSONArray()
        val sent = HashSet(iconsSent)
        for (pkg in shown) {
            if (pkg in sent || icons.length() >= 30) continue
            icons.put(JSONObject().put("pkg", pkg).put("name", name(pkg)).put("icon", icon(ctx, pkg) ?: JSONObject.NULL))
            sent += pkg
        }
        return JSONObject().put("days", days).put("icons", icons) to sent
    }

    private val names = HashMap<String, String>()

    /** The app's name as the phone shows it ("Home screen" for the launcher). */
    fun appName(ctx: Context, pkg: String): String = names.getOrPut(pkg) {
        if (pkg == Apps.home(ctx)) return@getOrPut if (com.goplay.lock.Prefs.get(ctx).ar()) "الشاشة الرئيسية" else "Home screen"
        val pm = ctx.packageManager
        runCatching { pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString() }.getOrDefault(pkg).take(100)
    }

    /** Today's apps from the lock's own count, for POST /child/usage (top 10, whole minutes). */
    fun lockApps(ctx: Context, date: String): JSONArray {
        val list = JSONArray()
        Prefs.get(ctx).appsMs(date).filterKeys { it != "?" }.entries.sortedByDescending { it.value }.take(10).forEach { (pkg, ms) ->
            val min = (ms / 60_000).toInt()
            if (min > 0) list.put(JSONObject().put("pkg", pkg).put("name", appName(ctx, pkg)).put("min", min))
        }
        return list
    }

    /** The app's icon as a 96 px PNG, base64. */
    private fun icon(ctx: Context, pkg: String): String? = runCatching {
        val d = ctx.packageManager.getApplicationIcon(pkg)
        val bmp = Bitmap.createBitmap(96, 96, Bitmap.Config.ARGB_8888)
        d.setBounds(0, 0, 96, 96)
        d.draw(Canvas(bmp))
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
        Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
    }.getOrNull()
}
