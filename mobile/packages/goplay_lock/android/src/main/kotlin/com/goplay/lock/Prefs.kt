package com.goplay.lock

import android.content.Context
import android.os.SystemClock
import android.provider.Settings
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate

/** The memory: a small private file on the phone that survives restarts. */
class Prefs private constructor(ctx: Context) {
    private val sp = ctx.getSharedPreferences("goplay_lock", Context.MODE_PRIVATE)

    /** How many times this phone has started. elapsedRealtime begins again at 0 on every start. */
    val boots = Settings.Global.getInt(ctx.contentResolver, Settings.Global.BOOT_COUNT, 0)

    // --- session (after pairing) ---
    fun saveSession(token: String, api: String) = sp.edit().putString("token", token).putString("api", api).apply()
    fun token(): String? = sp.getString("token", null)
    fun apiUrl(): String? = sp.getString("api", null)

    // --- the guard should run (set by start, cleared by stop) ---
    fun setActive(on: Boolean) = sp.edit().putBoolean("active", on).apply()
    fun isActive() = sp.getBoolean("active", false)

    // --- the policy (rules book) ---
    @Volatile private var cached: Policy? = null

    fun savePolicy(json: String, serverConfirmed: Boolean) {
        Policy.parse(json) // throws if broken: never save a policy we can't read
        val e = sp.edit().putString("policy", json)
        if (serverConfirmed) {
            JSONObject(json).optString("serverTime").takeIf { it.isNotEmpty() }?.let {
                e.putLong("serverTime", Instant.parse(it).toEpochMilli()).putLong("elapsedAtSync", SystemClock.elapsedRealtime())
                    .putInt("bootsAtSync", boots)
            }
        }
        e.apply()
        cached = null
    }

    fun policy(): Policy? = cached ?: sp.getString("policy", null)?.let { Policy.parse(it) }?.also { cached = it }
    fun policyJson(): String? = sp.getString("policy", null)
    fun serverTimeMs() = sp.getLong("serverTime", 0)
    fun elapsedAtSync() = sp.getLong("elapsedAtSync", 0)
    fun bootsAtSync() = sp.getInt("bootsAtSync", -1)

    // --- screen time counted on this phone, per Cairo day ---
    fun usedMs(date: String) = sp.getLong("used_$date", 0)
    fun resetUsed(date: String) = sp.edit().remove("used_$date").remove("apps_$date").apply()

    /** Where that day's counted time went: app → ms. It adds up to usedMs(date) (same count, same moment). */
    fun appsMs(date: String): Map<String, Long> = runCatching {
        val o = JSONObject(sp.getString("apps_$date", null) ?: return emptyMap())
        o.keys().asSequence().associateWith { o.getLong(it) }
    }.getOrDefault(emptyMap())

    /** Counts ms of screen time for the day, and for the app that was in front. Days older than 10 are dropped. */
    fun addUsedMs(date: String, pkg: String?, ms: Long) {
        val apps = runCatching { JSONObject(sp.getString("apps_$date", null) ?: "{}") }.getOrDefault(JSONObject())
        val key = pkg ?: "?"
        apps.put(key, apps.optLong(key) + ms)
        val e = sp.edit().putLong("used_$date", usedMs(date) + ms).putString("apps_$date", apps.toString())
        if (!sp.contains("apps_$date")) { // a new day: forget the old ones
            val oldest = runCatching { LocalDate.parse(date).minusDays(10).toString() }.getOrNull()
            if (oldest != null) sp.all.keys
                .filter { (it.startsWith("used_") || it.startsWith("apps_")) && it.substring(5) < oldest }
                .forEach { e.remove(it) }
        }
        e.apply()
    }

    // --- the app's language ("en" / "ar"): the lock screen and the time warnings use it ---
    fun lang(): String = sp.getString("lang", "en") ?: "en"
    fun setLang(code: String) = sp.edit().putString("lang", code).apply()

    /** The app's language is Arabic: pick the Arabic text. */
    fun ar() = lang() == "ar"

    fun clear() {
        val lang = lang() // the language is the phone's, not the pairing's: keep it
        sp.edit().clear().putString("lang", lang).apply(); cached = null
    }

    companion object {
        @Volatile private var inst: Prefs? = null
        fun get(c: Context) = inst ?: synchronized(this) { inst ?: Prefs(c.applicationContext).also { inst = it } }
    }
}

/** "What time is it really?" The child can change the phone clock but not elapsedRealtime (BR-27). */
object TrustedClock {
    fun now(p: Prefs): Long = at(
        p.serverTimeMs(), p.elapsedAtSync(), SystemClock.elapsedRealtime(),
        sameStart = p.boots == p.bootsAtSync(), phoneMs = System.currentTimeMillis(),
    )

    /**
     * The server's time plus what has passed since. After a restart [elapsed] counts from 0 again, so the old
     * number says nothing any more: the phone's own clock is used until the next sync (seconds, with internet).
     */
    internal fun at(serverMs: Long, elapsedAtSync: Long, elapsed: Long, sameStart: Boolean, phoneMs: Long): Long =
        if (serverMs > 0 && sameStart && elapsedAtSync in 1..elapsed) serverMs + (elapsed - elapsedAtSync) else phoneMs
}
