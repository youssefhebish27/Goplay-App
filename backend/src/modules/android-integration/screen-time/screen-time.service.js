// Description: Screen time on the server side: the policy the child phone follows,
// lock now / unlock, and the screen-time page for the parent.

import { prisma } from "../../../lib/prisma.js";
import { toDevice, toParent } from "../../../lib/live.js";
import { AppError } from "../../../utils/AppError.js";
import { TIMEZONE, cairoDate, isWeekend, scheduleActiveNow, scheduleEndsAt } from "../../../utils/time.js";
import { getOwnChild } from "../../children/children.service.js";
import { activeDevice, deviceView } from "../devices/devices.service.js";

const LOCK_MINUTES = [30, 60];

const activeLockOf = (lock) => (lock && (!lock.lockedUntil || lock.lockedUntil > new Date()) ? lock : null);

const activeSchedules = (childId) =>
  prisma.schedule.findMany({ where: { childId, enabled: true }, include: { pauses: { where: { date: new Date(cairoDate()) } } } });

// -> The schedule that keeps the phone locked now (Bedtime …); of two at once, the one that ends last
const runningOf = (schedules) =>
  schedules
    .filter((s) => s.enabled && s.pauses.length === 0 && scheduleActiveNow(s))
    .sort((a, b) => scheduleEndsAt(b) - scheduleEndsAt(a))[0];

const openUntilOf = (rule) => (rule.openUntil && rule.openUntil > new Date() ? rule.openUntil : null);

// -> Read first: the rules are always there (made with the child), so this is almost never a write
const rulesOf = async (childId) =>
  (await prisma.screenRule.findUnique({ where: { childId } })) ??
  prisma.screenRule.upsert({ where: { childId }, update: {}, create: { childId } });

// -> Everything the phone needs, in one object (also saved on the phone, so locks work offline)
export const buildPolicy = async (childId) => {
  const today = cairoDate();
  const day = new Date(today);
  const [rule, schedules, lock, usage, bonus, child] = await Promise.all([
    rulesOf(childId),
    prisma.schedule.findMany({ where: { childId, enabled: true }, include: { pauses: { where: { date: day } } } }),
    prisma.manualLock.findUnique({ where: { childId } }),
    prisma.usageDay.findUnique({ where: { childId_date: { childId, date: day } } }),
    prisma.bonusTime.aggregate({ where: { childId, date: day }, _sum: { minutes: true } }),
    prisma.child.findUnique({ where: { id: childId }, include: { parent: true } }),
  ]);
  const activeLock = activeLockOf(lock);
  return {
    version: rule.policyVersion,
    serverTime: new Date().toISOString(),
    timezone: TIMEZONE,
    date: today,
    todayLimitMin: isWeekend() ? rule.weekendLimitMin : rule.schoolDayLimitMin,
    limits: { schoolDayMin: rule.schoolDayLimitMin, weekendMin: rule.weekendLimitMin }, // C-02s / C-07 text
    missionsEarnTime: rule.missionsEarnTime,
    unlockMinutes: rule.unlockMinutes,
    maxEarnedPerDayMin: rule.maxEarnedPerDayMin,
    today: { usedMin: usage?.usedMin ?? 0, earnedMin: usage?.earnedMin ?? 0, bonusMin: bonus._sum.minutes ?? 0 },
    schedules: schedules.map((s) => ({
      id: s.id, name: s.name, days: s.days, start: s.start, end: s.end, pausedToday: s.pauses.length > 0,
    })),
    openUntil: openUntilOf(rule), // during a schedule: the parent opened the phone until this time
    manualLock: activeLock ? { until: activeLock.lockedUntil } : null,
    parent: { kidsCallMe: child.parent.kidsCallMe ?? "Mum", phone: child.parent.phone },
    child: { name: child.name, character: child.character },
  };
};

// -> C-05 Reward Shop on the child's phone: the parent's rewards, cheapest first (to look at only:
// stars come with missions in Part 2, so nothing can be bought yet)
export const rewardsForDevice = async (device) => {
  const child = await prisma.child.findUnique({ where: { id: device.childId }, select: { parentId: true } });
  const rewards = await prisma.reward.findMany({
    where: { parentId: child.parentId, hidden: false },
    select: { id: true, title: true, emoji: true, points: true },
    orderBy: [{ points: "asc" }, { createdAt: "asc" }],
  });
  return { stars: 0, rewards };
};

// -> Any change that affects the phone: +1 version. The phone sees it on its next GET /child/policy.
// (Push through FCM comes later with the notifications module.)
// closeOpening: also ends "open until …", when the schedule it was given for has changed.
export const policyChanged = (childId, { closeOpening = false } = {}) =>
  prisma.screenRule.upsert({
    where: { childId },
    update: { policyVersion: { increment: 1 }, ...(closeOpening && { openUntil: null }) },
    create: { childId, policyVersion: 2 },
  });

// -> P-16 Lock now: 30 / 60 minutes, or null = until the parent unlocks
export const lockNow = async (parentId, childId, minutes) => {
  const [, device, schedules, rule] = await Promise.all([
    getOwnChild(parentId, childId),
    activeDevice(childId),
    activeSchedules(childId),
    rulesOf(childId),
  ]);
  if (minutes !== null && !LOCK_MINUTES.includes(minutes)) {
    throw new AppError(400, "VALIDATION_ERROR", "minutes must be 30, 60 or null");
  }
  if (!device) throw new AppError(409, "NO_DEVICE", "No phone is connected yet");

  // Bedtime (or another schedule) already keeps the phone locked: a second lock would only replace its screen
  const running = runningOf(schedules);
  if (running && openUntilOf(rule)) {
    // the parent had opened it during Bedtime: locking again means Bedtime is back
    await prisma.screenRule.update({ where: { childId }, data: { openUntil: null, policyVersion: { increment: 1 } } });
    toDevice(device.id, "policy", {});
    return { lockedUntil: null, delivered: false, screenTime: await screenTime(parentId, childId) };
  }
  if (running) throw new AppError(409, "ALREADY_LOCKED", `The phone is already locked for ${running.name}`);

  const lockedUntil = minutes === null ? null : new Date(Date.now() + minutes * 60_000);
  await prisma.manualLock.upsert({
    where: { childId },
    update: { lockedUntil, createdAt: new Date() },
    create: { childId, lockedUntil },
  });
  await policyChanged(childId); // after the lock is saved, so a phone that sees the new version always sees the lock
  // tell the phone now: it locks while the parent's answer is still being prepared
  toDevice(device.id, "policy", {});
  return { lockedUntil, delivered: false, screenTime: await screenTime(parentId, childId) }; // the new state: no second request
};

// -> Open the phone during Bedtime (or another schedule): for some minutes, or null = until the schedule ends.
// The parent said yes, so it opens also when today's time is used up. After that the schedule locks it again.
export const openNow = async (parentId, childId, minutes) => {
  const [, device, schedules] = await Promise.all([
    getOwnChild(parentId, childId),
    activeDevice(childId),
    activeSchedules(childId),
    rulesOf(childId), // makes the rules if they are missing
  ]);
  if (!device) throw new AppError(409, "NO_DEVICE", "No phone is connected yet");
  const running = runningOf(schedules);
  if (!running) throw new AppError(409, "NOT_LOCKED", "The phone is not locked");

  const end = scheduleEndsAt(running);
  const asked = minutes === null ? end : new Date(Date.now() + minutes * 60_000);
  await prisma.manualLock.deleteMany({ where: { childId } }); // "Lock now" would keep it locked
  await prisma.screenRule.update({
    where: { childId },
    data: { openUntil: asked < end ? asked : end, policyVersion: { increment: 1 } },
  });
  toDevice(device.id, "policy", {});
  return screenTime(parentId, childId);
};

// -> P-16b Add time: more minutes for today only (the phone gets it with the next policy)
export const addTime = async (parentId, childId, minutes) => {
  await getOwnChild(parentId, childId);
  await prisma.bonusTime.create({ data: { childId, date: new Date(cairoDate()), minutes } });
  await policyChanged(childId);
  return screenTime(parentId, childId);
};

// -> P-15b Unlock now: ends the manual lock at once
export const unlock = async (parentId, childId) => {
  const [, device, lock] = await Promise.all([
    getOwnChild(parentId, childId),
    activeDevice(childId),
    prisma.manualLock.findUnique({ where: { childId } }),
  ]);
  if (!activeLockOf(lock)) throw new AppError(409, "NOT_LOCKED", "The phone is not locked");
  await prisma.manualLock.deleteMany({ where: { childId } }); // deleteMany: two quick taps must not crash
  await policyChanged(childId);
  if (device) toDevice(device.id, "policy", {});
  return screenTime(parentId, childId);
};

// -> P-15 everything for the screen-time page
export const screenTime = async (parentId, childId) => screenTimeOf(await getOwnChild(parentId, childId));

// -> The same for a child already checked (GET /home does it for every child of the parent)
export const screenTimeOf = async (child) => {
  const childId = child.id;
  const [policy, rule, schedules, device] = await Promise.all([
    buildPolicy(childId),
    rulesOf(childId),
    prisma.schedule.findMany({ where: { childId }, include: { pauses: { where: { date: new Date(cairoDate()) } } } }),
    activeDevice(childId),
  ]);

  const t = policy.today;
  const allowedMin = policy.todayLimitMin + t.earnedMin + t.bonusMin;
  const running = runningOf(schedules);
  const openUntil = running && !policy.manualLock ? policy.openUntil : null;

  let lockState = "OPEN";
  if (!device) lockState = "NO_PHONE";
  else if (policy.manualLock) lockState = "MANUAL";
  else if (running && !openUntil) lockState = "SCHEDULE";
  else if (!openUntil && t.usedMin >= allowedMin) lockState = "TIME_UP";

  return {
    childId,
    child, // name, hero, interests…: the child's page needs one request only
    lockState,
    lockedUntil: policy.manualLock?.until ?? null,
    scheduleName: lockState === "SCHEDULE" ? running.name : null,
    openUntil, // the parent opened the phone during a schedule until this time
    delivered: !!device && device.ackedPolicyVersion >= rule.policyVersion,
    today: { usedMin: t.usedMin, limitMin: policy.todayLimitMin, earnedMin: t.earnedMin, bonusMin: t.bonusMin, allowedMin },
    inUse: !!device && lockState === "OPEN" && usingNow(childId), // the child is on the phone now: the parent's timer runs
    rules: {
      schoolDayLimitMin: rule.schoolDayLimitMin, weekendLimitMin: rule.weekendLimitMin,
      missionsEarnTime: rule.missionsEarnTime, unlockMinutes: rule.unlockMinutes,
      maxEarnedPerDayMin: rule.maxEarnedPerDayMin, policyVersion: rule.policyVersion,
    },
    schedules: schedules.map((s) => ({
      id: s.id, name: s.name, icon: s.icon, days: s.days, start: s.start, end: s.end, enabled: s.enabled,
      pausedToday: s.pauses.length > 0, activeNow: scheduleActiveNow(s),
    })),
    device: device ? deviceView(device) : null,
    protection: device
      ? { ok: device.protectionOk, missing: device.missingPermissions, since: device.protectionOffSince }
      : null,
  };
};

// -> POST /child/usage: the phone counts the minutes; the server keeps the biggest number it was told
// for that day (a late or repeated report never lowers it). Only today and yesterday are taken.
// The phone says every 30 s whether it is being used right now; kept in memory only (it is a live hint for the
// parent's countdown, not a record). Older than 75 s = not in use.
const inUseNow = new Map(); // childId → { inUse, at, timer }
const usingNow = (childId) => {
  const x = inUseNow.get(childId);
  return !!x && x.inUse && Date.now() - x.at < 75_000;
};

// The phone went silent while it was in use (no internet, switched off): after 75 s the parent's timer stops too
const setInUse = (childId, inUse) => {
  clearTimeout(inUseNow.get(childId)?.timer);
  const timer = !inUse ? null : setTimeout(async () => {
    inUseNow.delete(childId);
    const child = await prisma.child.findUnique({ where: { id: childId }, select: { parentId: true } }).catch(() => null);
    if (child) toParent(child.parentId, "changed", { childId });
  }, 75_000);
  timer?.unref();
  inUseNow.set(childId, { inUse, at: Date.now(), timer });
};

const topTen = (apps) => apps.filter((a) => a.min > 0).sort((a, b) => b.min - a.min).slice(0, 10);

export const saveUsage = async (device, date, usedMin, inUse, apps) => {
  if (inUse !== undefined) setInUse(device.childId, inUse);
  const today = cairoDate();
  const yesterday = cairoDate(new Date(Date.now() - 24 * 60 * 60 * 1000));
  if (date !== today && date !== yesterday) throw new AppError(400, "BAD_DATE", "Only today or yesterday");
  const key = { childId_date: { childId: device.childId, date: new Date(date) } };
  const old = await prisma.usageDay.findUnique({ where: key });
  const list = apps && topTen(apps); // the apps come from the same count as the minutes: saved together
  if (!old) await prisma.usageDay.create({ data: { childId: device.childId, date: new Date(date), usedMin, ...(list && { apps: list }) } });
  else if (usedMin > old.usedMin || (list && usedMin === old.usedMin))
    await prisma.usageDay.update({ where: key, data: { usedMin, ...(list && { apps: list }) } });
  await prisma.childDevice.update({ where: { id: device.id }, data: { lastSeenAt: new Date() } });
  return { date, usedMin: Math.max(usedMin, old?.usedMin ?? 0) };
};

// -> POST /child/usage-report: Android's own records (UsageStatsManager) for up to the last 10 days.
// Past days: the minutes and the top apps (the minutes never go down). Today: only the top apps; today's
// minutes come from /child/usage, the same count the lock uses.
export const saveUsageReport = async (device, days, icons = []) => {
  const today = cairoDate();
  const oldest = cairoDate(new Date(Date.now() - 10 * 24 * 60 * 60 * 1000));
  for (const d of days) {
    if (d.date > today || d.date < oldest) continue;
    const key = { childId_date: { childId: device.childId, date: new Date(d.date) } };
    const old = await prisma.usageDay.findUnique({ where: key });
    const apps = topTen(d.apps);
    const usedMin = d.date === today ? (old?.usedMin ?? 0) : Math.max(old?.usedMin ?? 0, d.usedMin);
    if (!old) await prisma.usageDay.create({ data: { childId: device.childId, date: new Date(d.date), usedMin, apps } });
    else await prisma.usageDay.update({ where: key, data: { usedMin, apps } });
  }
  for (const a of icons) {
    await prisma.appInfo.upsert({
      where: { pkg: a.pkg },
      create: { pkg: a.pkg, name: a.name, icon: a.icon },
      update: { name: a.name, ...(a.icon && { icon: a.icon }) },
    });
  }
  return { saved: days.length };
};

const top = (lists, n) => {
  const sum = new Map();
  for (const list of lists) for (const a of list ?? []) sum.set(a.pkg, { ...a, min: (sum.get(a.pkg)?.min ?? 0) + a.min });
  return [...sum.values()].sort((a, b) => b.min - a.min).slice(0, n);
};

// -> GET /children/:id/usage: the last 7 Cairo days, oldest first, 0 for days with no report (P-15 chart),
// and the top 5 apps today and this week (name + icon).
export const usageWeek = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  const days = [...Array(7)].map((_, i) => cairoDate(new Date(Date.now() - (6 - i) * 24 * 60 * 60 * 1000)));
  const rows = await prisma.usageDay.findMany({
    where: { childId, date: { gte: new Date(days[0]), lte: new Date(days[6]) } },
  });
  const byDay = Object.fromEntries(rows.map((r) => [r.date.toISOString().slice(0, 10), r]));
  const list = days.map((date) => ({ date, usedMin: byDay[date]?.usedMin ?? 0 }));
  const avgMin = Math.round(list.reduce((s, d) => s + d.usedMin, 0) / list.length);
  const todayApps = top([byDay[days[6]]?.apps], 5);
  const weekApps = top(rows.map((r) => r.apps), 5);
  const infos = await prisma.appInfo.findMany({ where: { pkg: { in: [...new Set([...todayApps, ...weekApps].map((a) => a.pkg))] } } });
  const info = Object.fromEntries(infos.map((i) => [i.pkg, i]));
  const view = (a) => ({ pkg: a.pkg, name: info[a.pkg]?.name ?? a.name, min: a.min, icon: info[a.pkg]?.icon ?? null });
  return { days: list, avgMin, topApps: { today: todayApps.map(view), week: weekApps.map(view) } };
};

// -> GET /child/policy: the phone's sync. It is also the heartbeat and the "got it" ack.
export const policyForDevice = async (device) => {
  const policy = await buildPolicy(device.childId);
  // the answer (maybe a lock) doesn't wait for this note
  ackPolicy(device, policy.version).catch((e) => console.error("policy ack not saved", e.message));
  return policy;
};

const ackPolicy = async (device, version) => {
  await prisma.childDevice.update({
    where: { id: device.id },
    data: { lastSeenAt: new Date(), ackedPolicyVersion: version },
  });
  if (version > device.ackedPolicyVersion) {
    // the phone has the new rules now (Lock now "delivered"): the parent's screen updates at once
    const child = await prisma.child.findUnique({ where: { id: device.childId }, select: { parentId: true } });
    if (child) toParent(child.parentId, "changed", { childId: device.childId });
  }
};
