// The parent opened the phone during Bedtime ("until it ends"), then changed the schedule:
// that opening must end, or switching Bedtime on again leaves the phone open.

import { afterEach, beforeEach, expect, test, vi } from "vitest";

const db = vi.hoisted(() => ({ schedule: null, rule: null }));

vi.mock("../src/lib/prisma.js", () => ({
  prisma: {
    schedule: {
      findFirst: async () => ({ ...db.schedule }),
      update: async ({ data }) => Object.assign(db.schedule, data),
      delete: async () => (db.schedule = null),
    },
    screenRule: { upsert: async ({ update }) => {
      const { policyVersion, ...rest } = update;
      Object.assign(db.rule, rest, { policyVersion: db.rule.policyVersion + policyVersion.increment });
    } },
  },
}));
vi.mock("../src/modules/children/children.service.js", () => ({ getOwnChild: async () => ({ id: "c1" }) }));
vi.mock("../src/modules/android-integration/devices/devices.service.js", () => ({ activeDevice: async () => null, deviceView: (d) => d }));

const { update, remove } = await import("../src/modules/android-integration/schedules/schedules.service.js");
const { scheduleActiveNow } = await import("../src/utils/time.js");

const opened = new Date("2026-12-20T05:00:00+02:00");
const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

beforeEach(() => {
  vi.useFakeTimers({ now: new Date("2026-12-20T03:00:00+02:00") }); // inside Bedtime 01:00–05:00, Cairo
  db.schedule = { id: "s1", name: "Bedtime", icon: "🌙", days: [...DAYS], start: "01:00", end: "05:00", enabled: true };
  db.rule = { openUntil: opened, policyVersion: 7 };
});
afterEach(() => vi.useRealTimers());

test("off and on again: Bedtime locks", async () => {
  await update("p1", "c1", "s1", { enabled: false });
  await update("p1", "c1", "s1", { enabled: true });
  expect(db.rule).toEqual({ openUntil: null, policyVersion: 9 });
});

test("new times end the opening", async () => {
  await update("p1", "c1", "s1", { end: "06:00" });
  expect(db.rule.openUntil).toBeNull();
});

test("removing the schedule ends the opening", async () => {
  await remove("p1", "c1", "s1");
  expect(db.rule.openUntil).toBeNull();
});

test("a new name, or saving the same times, keeps the opening", async () => {
  await update("p1", "c1", "s1", { name: "Sleep", start: "01:00", end: "05:00", days: [...DAYS].reverse(), enabled: true });
  expect(db.rule.openUntil).toBe(opened);
});

test("changing another schedule that is not running keeps the opening", async () => {
  Object.assign(db.schedule, { name: "School", start: "08:00", end: "14:00" });
  await update("p1", "c1", "s1", { enabled: false });
  expect(db.rule.openUntil).toBe(opened);
});

test("1 AM to 5 AM is active only from 1 to 5, every minute of a week", () => {
  const t0 = Date.parse("2026-12-20T00:00:00+02:00");
  const wrong = [...Array(7 * 1440).keys()].filter((m) => {
    const hour = Math.floor((m % 1440) / 60);
    return scheduleActiveNow(db.schedule, new Date(t0 + m * 60_000)) !== (hour >= 1 && hour < 5);
  });
  expect(wrong).toEqual([]);
});
