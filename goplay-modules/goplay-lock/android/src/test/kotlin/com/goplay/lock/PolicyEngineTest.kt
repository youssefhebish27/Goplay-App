package com.goplay.lock

import java.time.LocalTime
import java.time.ZonedDateTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Runs on the laptop, no phone: cd example/android && gradlew :goplay_lock:testDebugUnitTest */
internal class PolicyEngineTest {
    private val ALL = setOf("SAT", "SUN", "MON", "TUE", "WED", "THU", "FRI")

    // Monday 7 Dec 2026 in Cairo
    private fun at(h: Int, m: Int, day: Int = 7) =
        ZonedDateTime.of(2026, 12, day, h, m, 0, 0, PolicyEngine.CAIRO).toInstant().toEpochMilli()

    private fun policy(limit: Int = 60, vararg s: ScheduleRule, manual: Boolean = false, until: Long? = null, bonus: Int = 0) =
        Policy(version = 1, date = "2026-12-07", todayLimitMin = limit, schedules = s.toList(), manualLock = manual, manualUntilMs = until, bonusMin = bonus)

    @Test fun open_with_minutes_left() = assertEquals(LockState.Open(20), PolicyEngine.decide(policy(60), at(10, 0), 40))
    @Test fun time_up_at_the_limit() = assertTrue(PolicyEngine.decide(policy(60), at(10, 0), 60) is LockState.TimeUp)
    @Test fun bonus_adds_time() = assertEquals(LockState.Open(10), PolicyEngine.decide(policy(60, bonus = 15), at(10, 0), 65))

    @Test fun schedule_inside() {
        val s = ScheduleRule("School", setOf("MON"), LocalTime.of(8, 0), LocalTime.of(14, 0))
        assertTrue(PolicyEngine.decide(policy(60, s), at(9, 0), 0) is LockState.Schedule)
        assertEquals(LockState.Open(60), PolicyEngine.decide(policy(60, s), at(14, 0), 0)) // end is not inside
    }

    @Test fun schedule_wrong_day() {
        val s = ScheduleRule("School", setOf("SUN"), LocalTime.of(8, 0), LocalTime.of(14, 0))
        assertEquals(LockState.Open(60), PolicyEngine.decide(policy(60, s), at(9, 0), 0))
    }

    @Test fun bedtime_crosses_midnight() {
        val bed = ScheduleRule("Bedtime", setOf("MON"), LocalTime.of(21, 0), LocalTime.of(7, 0))
        assertTrue(PolicyEngine.decide(policy(60, bed), at(22, 0), 0) is LockState.Schedule)        // Monday night
        assertTrue(PolicyEngine.decide(policy(60, bed), at(6, 30, day = 8), 0) is LockState.Schedule) // Tuesday morning
        assertEquals(LockState.Open(60), PolicyEngine.decide(policy(60, bed), at(7, 0, day = 8), 0))
        val s = PolicyEngine.decide(policy(60, bed), at(22, 0), 0) as LockState.Schedule
        assertEquals(at(7, 0, day = 8), s.endsAtMs)
    }

    @Test fun paused_schedule_is_ignored() {
        val s = ScheduleRule("School", ALL, LocalTime.of(8, 0), LocalTime.of(14, 0), pausedToday = true)
        assertEquals(LockState.Open(60), PolicyEngine.decide(policy(60, s), at(9, 0), 0))
    }

    @Test fun manual_lock_wins_over_everything() {
        val s = ScheduleRule("School", ALL, LocalTime.of(8, 0), LocalTime.of(14, 0))
        assertEquals(LockState.Manual(null), PolicyEngine.decide(policy(60, s, manual = true), at(9, 0), 999))
    }

    @Test fun manual_lock_ends() {
        val p = policy(60, manual = true, until = at(10, 0))
        assertTrue(PolicyEngine.decide(p, at(9, 59), 0) is LockState.Manual)
        assertEquals(LockState.Open(60), PolicyEngine.decide(p, at(10, 0), 0))
    }

    @Test fun cairo_day() = assertEquals("2026-12-08", CairoDay.of(at(0, 30, day = 8)))
}
