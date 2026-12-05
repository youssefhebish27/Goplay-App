package com.goplay.lock

import android.content.Context
import android.os.SystemClock
import org.json.JSONObject
import java.time.Instant

/** The memory: a small private file on the phone that survives restarts. */
class Prefs private constructor(ctx: Context) {
    private val sp = ctx.getSharedPreferences("goplay_lock", Context.MODE_PRIVATE)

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
            }
        }
        e.apply()
        cached = null
    }

    fun policy(): Policy? = cached ?: sp.getString("policy", null)?.let { Policy.parse(it) }?.also { cached = it }
    fun policyJson(): String? = sp.getString("policy", null)
    fun serverTimeMs() = sp.getLong("serverTime", 0)
    fun elapsedAtSync() = sp.getLong("elapsedAtSync", 0)

    // --- screen time counted on this phone, per Cairo day ---
    fun usedMs(date: String) = sp.getLong("used_$date", 0)
    fun addUsedMs(date: String, ms: Long) = sp.edit().putLong("used_$date", usedMs(date) + ms).apply()
    fun resetUsed(date: String) = sp.edit().remove("used_$date").apply()

    fun clear() { sp.edit().clear().apply(); cached = null }

    companion object {
        @Volatile private var inst: Prefs? = null
        fun get(c: Context) = inst ?: synchronized(this) { inst ?: Prefs(c.applicationContext).also { inst = it } }
    }
}

/** "What time is it really?" The child can change the phone clock but not elapsedRealtime (BR-27). */
object TrustedClock {
    fun now(p: Prefs): Long {
        val serverMs = p.serverTimeMs()
        val at = p.elapsedAtSync()
        val el = SystemClock.elapsedRealtime()
        return if (serverMs > 0 && at in 1..el) serverMs + (el - at)
        else System.currentTimeMillis() // no server time yet, or just rebooted: until the next sync
    }
}
