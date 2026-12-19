package com.goplay.lock

import org.json.JSONObject
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

// ---------------------------------------------------------------------------
// The "brain": the rules book (Policy) and the decision (PolicyEngine).
// Pure Kotlin, no Android inside, so it can be unit-tested on the laptop.
// ---------------------------------------------------------------------------

data class ScheduleRule(
    val name: String,
    val days: Set<String>,          // "SUN", "MON" … like the server
    val start: LocalTime,
    val end: LocalTime,
    val pausedToday: Boolean = false,
)

data class Policy(
    val version: Int,
    val date: String,               // the day this policy was built for, "2026-12-08"
    val todayLimitMin: Int,
    val missionsEarnTime: Boolean = false,
    val maxEarnedPerDayMin: Int = 0,
    val usedMinServer: Int = 0,     // today's minutes the server already knows
    val earnedMin: Int = 0,
    val bonusMin: Int = 0,
    val schedules: List<ScheduleRule> = emptyList(),
    val manualLock: Boolean = false,
    val manualUntilMs: Long? = null, // null = until the parent unlocks
    val openUntilMs: Long? = null,  // the parent opened the phone during a schedule (Bedtime) until then
    val parentPhone: String? = null,
    val kidsCallMe: String? = null,
    val childName: String? = null,
    val character: String? = null,
    val schoolDayMin: Int? = null,  // the two daily limits, so a new day can start with no internet
    val weekendMin: Int? = null,
) {
    /**
     * The rules for [day]. After midnight, and until the server sends the new day's policy (maybe hours, with no
     * internet), a new day starts clean: its own limit (school day or weekend), nothing used, and no extra
     * minutes left over from yesterday. Schedules and "Lock now" go on as they are: midnight never ends them.
     */
    fun forDay(day: String): Policy {
        if (day == date) return this
        val weekend = LocalDate.parse(day).dayOfWeek.let { it == DayOfWeek.FRIDAY || it == DayOfWeek.SATURDAY } // Egypt
        return copy(
            date = day,
            todayLimitMin = (if (weekend) weekendMin else schoolDayMin) ?: todayLimitMin,
            usedMinServer = 0, earnedMin = 0, bonusMin = 0,
            schedules = schedules.map { it.copy(pausedToday = false) },
        )
    }

    companion object {
        /** Reads the JSON the server sends (GET /child/policy → data). */
        fun parse(s: String): Policy {
            val o = JSONObject(s)
            val today = o.optJSONObject("today") ?: JSONObject()
            val limits = o.optJSONObject("limits")
            val ml = o.optJSONObject("manualLock")
            val arr = o.optJSONArray("schedules")
            val sch = if (arr == null) emptyList() else (0 until arr.length()).map { arr.getJSONObject(it) }.map {
                val d = it.getJSONArray("days")
                ScheduleRule(
                    it.optString("name", "Schedule"),
                    (0 until d.length()).map(d::getString).toSet(),
                    LocalTime.parse(it.getString("start")),
                    LocalTime.parse(it.getString("end")),
                    it.optBoolean("pausedToday"),
                )
            }
            return Policy(
                version = o.optInt("version"),
                date = o.optString("date"),
                todayLimitMin = o.getInt("todayLimitMin"),
                missionsEarnTime = o.optBoolean("missionsEarnTime"),
                maxEarnedPerDayMin = o.optInt("maxEarnedPerDayMin"),
                usedMinServer = today.optInt("usedMin"),
                earnedMin = today.optInt("earnedMin"),
                bonusMin = today.optInt("bonusMin"),
                schedules = sch,
                manualLock = ml != null,
                manualUntilMs = ml?.optString("until")?.takeIf { it.isNotEmpty() && it != "null" }
                    ?.let { Instant.parse(it).toEpochMilli() },
                openUntilMs = o.optString("openUntil").takeIf { it.isNotEmpty() && it != "null" }?.let { Instant.parse(it).toEpochMilli() },
                parentPhone = o.optJSONObject("parent")?.optString("phone")?.takeIf { it.isNotEmpty() },
                kidsCallMe = o.optJSONObject("parent")?.optString("kidsCallMe")?.takeIf { it.isNotEmpty() },
                childName = o.optJSONObject("child")?.optString("name")?.takeIf { it.isNotEmpty() },
                character = o.optJSONObject("child")?.optString("character")?.takeIf { it.isNotEmpty() },
                schoolDayMin = limits?.optInt("schoolDayMin", -1)?.takeIf { it >= 0 },
                weekendMin = limits?.optInt("weekendMin", -1)?.takeIf { it >= 0 },
            )
        }
    }
}

sealed class LockState {
    /** [untilMs]: only when the parent opened the phone during a schedule; then the schedule locks it again. */
    data class Open(val minutesLeft: Int, val untilMs: Long? = null) : LockState()
    data class TimeUp(val canEarn: Boolean) : LockState()                   // C-05 (false → C-05b)
    data class Schedule(val name: String, val endsAtMs: Long) : LockState() // C-06
    data class Manual(val untilMs: Long?) : LockState()                     // C-06b
    val isLocked get() = this !is Open
}

object PolicyEngine {
    val CAIRO: ZoneId = ZoneId.of("Africa/Cairo")

    /**
     * Strongest lock wins: Lock now > Schedule > Time's up (BR-06).
     * Midnight (BR-04) gives a new day's time, so it ends only "Time's up". Inside Bedtime (21:00–07:00)
     * the phone stays locked, and the new day's time waits until Bedtime ends.
     * The parent can open the phone during a schedule until a time: then it is open, also with no time left today.
     */
    fun decide(p: Policy, nowMs: Long, usedMin: Int): LockState {
        if (p.manualLock && (p.manualUntilMs == null || nowMs < p.manualUntilMs)) return LockState.Manual(p.manualUntilMs)
        val now = Instant.ofEpochMilli(nowMs).atZone(CAIRO)
        p.schedules.firstOrNull { !it.pausedToday && it.isActive(now) }?.let {
            if (p.openUntilMs != null && nowMs < p.openUntilMs) // rounded up: never "0 minutes left" while it is open
                return LockState.Open(((p.openUntilMs - nowMs + 59_999) / 60_000).toInt(), p.openUntilMs)
            return LockState.Schedule(it.name, it.endMs(now))
        }
        val allowed = p.todayLimitMin + p.earnedMin + p.bonusMin
        if (usedMin >= allowed) return LockState.TimeUp(p.missionsEarnTime && p.earnedMin < p.maxEarnedPerDayMin)
        return LockState.Open(allowed - usedMin)
    }
}

private fun day(z: ZonedDateTime) = z.dayOfWeek.name.take(3)

fun ScheduleRule.isActive(now: ZonedDateTime): Boolean {
    val t = now.toLocalTime()
    return if (start <= end) day(now) in days && t >= start && t < end                       // 08:00–14:00
    else (day(now) in days && t >= start) || (day(now.minusDays(1)) in days && t < end)       // 21:00–07:00 crosses midnight
}

fun ScheduleRule.endMs(now: ZonedDateTime): Long {
    var e = now.with(end)
    if (!e.isAfter(now)) e = e.plusDays(1)
    return e.toInstant().toEpochMilli()
}

object CairoDay {
    fun of(ms: Long): String = Instant.ofEpochMilli(ms).atZone(PolicyEngine.CAIRO).toLocalDate().toString()
}
