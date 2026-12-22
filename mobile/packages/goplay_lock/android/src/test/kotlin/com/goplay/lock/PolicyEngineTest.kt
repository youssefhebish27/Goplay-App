package com.goplay.lock

import java.time.LocalDateTime
import java.time.LocalTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** What the phone does around midnight. 2026-12-20 is a Sunday; 2026-12-25 is a Friday (weekend). */
class PolicyEngineTest {
    private val all = setOf("SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT")
    private fun rule(name: String, from: String, to: String, days: Set<String> = all) =
        ScheduleRule(name, days, LocalTime.parse(from), LocalTime.parse(to))
    private val bedtime = rule("Bedtime", "21:00", "07:00")
    private fun ms(t: String) = LocalDateTime.parse(t).atZone(PolicyEngine.CAIRO).toInstant().toEpochMilli()

    /** The same steps as GuardService.tick(). */
    private fun at(p: Policy, t: String, used: Int): LockState {
        val now = ms(t)
        val day = p.forDay(CairoDay.of(now))
        return PolicyEngine.decide(day, now, maxOf(used, day.usedMinServer))
    }

    private val p = Policy(
        version = 1, date = "2026-12-20", todayLimitMin = 30, usedMinServer = 30,
        schoolDayMin = 30, weekendMin = 120, schedules = listOf(bedtime),
    )

    @Test fun timeUpThenBedtimeThenMidnightStaysLockedUntilMorning() {
        assertIs<LockState.TimeUp>(at(p, "2026-12-20T20:59:00", 30))
        for (t in listOf("2026-12-20T21:00:00", "2026-12-20T23:59:59", "2026-12-21T00:00:00", "2026-12-21T06:59:59")) {
            val s = at(p, t, if (t < "2026-12-21") 30 else 0)
            assertIs<LockState.Schedule>(s, t)
            assertEquals(ms("2026-12-21T07:00:00"), s.endsAtMs, t)
        }
        assertEquals(LockState.Open(30), at(p, "2026-12-21T07:00:00", 0)) // the whole new day's time is still there
    }

    @Test fun noBedtimeOpensAtMidnightWithTheNewDaysTime() {
        val free = p.copy(schedules = emptyList())
        assertIs<LockState.TimeUp>(at(free, "2026-12-20T23:59:59", 30))
        assertEquals(LockState.Open(30), at(free, "2026-12-21T00:00:00", 0))
    }

    @Test fun offlineAtMidnightYesterdaysExtraTimeIsGone() {
        val extra = p.copy(schedules = emptyList(), bonusMin = 60, earnedMin = 30)
        assertEquals(LockState.Open(90), at(extra, "2026-12-20T23:00:00", 30))
        assertEquals(LockState.Open(30), at(extra, "2026-12-21T00:00:00", 0))
    }

    @Test fun offlineFromThursdayToFridayUsesTheWeekendLimit() {
        val thursday = p.copy(date = "2026-12-24")
        assertEquals(LockState.Open(120), at(thursday, "2026-12-25T08:00:00", 0))
        assertEquals(LockState.Open(30), at(thursday, "2026-12-27T08:00:00", 0)) // Sunday
    }

    @Test fun bedtimeThatStartsAfterMidnight() {
        val late = p.copy(schedules = listOf(rule("Bedtime", "00:00", "07:00")))
        assertIs<LockState.TimeUp>(at(late, "2026-12-20T23:59:59", 30))
        assertIs<LockState.Schedule>(at(late, "2026-12-21T00:00:00", 0)) // not one open second in between
    }

    @Test fun bedtimeBelongsToTheNightItStarted() {
        val sundayOnly = p.copy(schedules = listOf(rule("Bedtime", "21:00", "07:00", setOf("SUN"))))
        assertIs<LockState.Schedule>(at(sundayOnly, "2026-12-21T03:00:00", 0)) // Monday 3 AM = Sunday's night
        assertIs<LockState.Open>(at(sundayOnly, "2026-12-21T22:00:00", 0))
    }

    @Test fun openedDuringBedtimeThenBedtimeLocksAgain() {
        val open = p.copy(openUntilMs = ms("2026-12-20T22:30:00"))
        // open also with no time left today, and Bedtime is back on the second
        assertEquals(LockState.Open(60, open.openUntilMs), at(open, "2026-12-20T21:30:00", 30))
        assertEquals(LockState.Open(1, open.openUntilMs), at(open, "2026-12-20T22:29:59", 30))
        assertIs<LockState.Schedule>(at(open, "2026-12-20T22:30:00", 30))
        assertIs<LockState.Manual>(at(open.copy(manualLock = true), "2026-12-20T21:30:00", 30)) // Lock now is stronger
    }

    @Test fun openedPastMidnightStaysOpenAndGivesNothingAfterBedtime() {
        val open = p.copy(openUntilMs = ms("2026-12-21T07:00:00"))
        assertIs<LockState.Open>(at(open, "2026-12-21T00:00:00", 30))
        assertIs<LockState.Open>(at(open, "2026-12-21T06:59:59", 30))
        assertIs<LockState.TimeUp>(at(open, "2026-12-21T07:00:00", 30)) // the daily limit counts again
        val noBedtime = open.copy(schedules = emptyList())
        assertIs<LockState.TimeUp>(at(noBedtime, "2026-12-21T01:00:00", 30)) // Bedtime deleted: nothing left to open
    }

    @Test fun oneToFiveLocksOnlyFromOneToFive() {
        val on = p.copy(todayLimitMin = 1440, schoolDayMin = 1440, weekendMin = 1440, usedMinServer = 0,
            schedules = listOf(rule("Bedtime", "01:00", "05:00")))
        for (m in 0 until 7 * 1440) { // every minute of a week
            val t = ms("2026-12-20T00:00:00") + m * 60_000L
            val locked = PolicyEngine.decide(on.forDay(CairoDay.of(t)), t, 0).isLocked
            assertEquals(m % 1440 / 60 in 1..4, locked, "minute $m")
        }
    }

    @Test fun theClockAfterARestart() {
        val server = ms("2026-12-20T22:00:00"); val hour = 3_600_000L
        assertEquals(server + hour, TrustedClock.at(server, 5_000, 5_000 + hour, sameStart = true, phoneMs = 1))
        // restarted, no internet: 2 hours after the start is not "2 hours after the last sync"
        val phone = ms("2026-12-21T09:00:00")
        assertEquals(phone, TrustedClock.at(server, 5_000, 2 * hour, sameStart = false, phoneMs = phone))
        assertEquals(phone, TrustedClock.at(0, 0, hour, sameStart = true, phoneMs = phone)) // never synced
    }

    @Test fun lockNowGoesOnPastMidnight() {
        val manual = p.copy(schedules = emptyList(), manualLock = true)
        assertIs<LockState.Manual>(at(manual, "2026-12-21T00:00:00", 0))
    }
}
