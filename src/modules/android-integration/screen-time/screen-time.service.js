// Description: Screen time on the server side: the policy the child phone follows,
// lock now / unlock, and the screen-time page for the parent.

import { prisma } from "../../../lib/prisma.js";
import { AppError } from "../../../utils/AppError.js";
import { TIMEZONE, cairoDate, isWeekend, scheduleActiveNow } from "../../../utils/time.js";
import { getOwnChild } from "../../children/children.service.js";
import { activeDevice, deviceView } from "../devices/devices.service.js";

const LOCK_MINUTES = [30, 60];

const activeLockOf = (lock) => (lock && (!lock.lockedUntil || lock.lockedUntil > new Date()) ? lock : null);

// -> Everything the phone needs, in one object (also saved on the phone, so locks work offline)
export const buildPolicy = async (childId) => {
  const today = cairoDate();
  const day = new Date(today);
  const [rule, schedules, lock, usage, bonus, child] = await Promise.all([
    prisma.screenRule.upsert({ where: { childId }, update: {}, create: { childId } }),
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
    missionsEarnTime: rule.missionsEarnTime,
    unlockMinutes: rule.unlockMinutes,
    maxEarnedPerDayMin: rule.maxEarnedPerDayMin,
    today: { usedMin: usage?.usedMin ?? 0, earnedMin: usage?.earnedMin ?? 0, bonusMin: bonus._sum.minutes ?? 0 },
    schedules: schedules.map((s) => ({
      id: s.id, name: s.name, days: s.days, start: s.start, end: s.end, pausedToday: s.pauses.length > 0,
    })),
    manualLock: activeLock ? { until: activeLock.lockedUntil } : null,
    parent: { kidsCallMe: child.parent.kidsCallMe ?? "Mum", phone: child.parent.phone },
    child: { name: child.name, character: child.character },
  };
};

// -> Any change that affects the phone: +1 version. The phone sees it on its next GET /child/policy.
// (Push through FCM comes later with the notifications module.)
export const policyChanged = (childId) =>
  prisma.screenRule.upsert({
    where: { childId },
    update: { policyVersion: { increment: 1 } },
    create: { childId, policyVersion: 2 },
  });

// -> P-16 Lock now: 30 / 60 minutes, or null = until the parent unlocks
export const lockNow = async (parentId, childId, minutes) => {
  await getOwnChild(parentId, childId);
  if (minutes !== null && !LOCK_MINUTES.includes(minutes)) {
    throw new AppError(400, "VALIDATION_ERROR", "minutes must be 30, 60 or null");
  }
  if (!(await activeDevice(childId))) throw new AppError(409, "NO_DEVICE", "No phone is connected yet");

  const lockedUntil = minutes === null ? null : new Date(Date.now() + minutes * 60_000);
  await prisma.manualLock.upsert({
    where: { childId },
    update: { lockedUntil, createdAt: new Date() },
    create: { childId, lockedUntil },
  });
  await policyChanged(childId);
  return { lockedUntil, delivered: false };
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
  await getOwnChild(parentId, childId);
  const lock = await prisma.manualLock.findUnique({ where: { childId } });
  if (!activeLockOf(lock)) throw new AppError(409, "NOT_LOCKED", "The phone is not locked");
  await prisma.manualLock.delete({ where: { childId } });
  await policyChanged(childId);
};

// -> P-15 everything for the screen-time page
export const screenTime = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  const policy = await buildPolicy(childId);
  const [rule, schedules, device] = await Promise.all([
    prisma.screenRule.findUnique({ where: { childId } }),
    prisma.schedule.findMany({ where: { childId }, include: { pauses: { where: { date: new Date(policy.date) } } } }),
    activeDevice(childId),
  ]);

  const t = policy.today;
  const allowedMin = policy.todayLimitMin + t.earnedMin + t.bonusMin;
  const running = schedules.find((s) => s.enabled && s.pauses.length === 0 && scheduleActiveNow(s));

  let lockState = "OPEN";
  if (!device) lockState = "NO_PHONE";
  else if (policy.manualLock) lockState = "MANUAL";
  else if (running) lockState = "SCHEDULE";
  else if (t.usedMin >= allowedMin) lockState = "TIME_UP";

  return {
    childId,
    lockState,
    lockedUntil: policy.manualLock?.until ?? null,
    scheduleName: lockState === "SCHEDULE" ? running.name : null,
    delivered: !!device && device.ackedPolicyVersion >= rule.policyVersion,
    today: { usedMin: t.usedMin, limitMin: policy.todayLimitMin, earnedMin: t.earnedMin, bonusMin: t.bonusMin, allowedMin },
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

// -> GET /child/policy: the phone's sync. It is also the heartbeat and the "got it" ack.
export const policyForDevice = async (device) => {
  const policy = await buildPolicy(device.childId);
  await prisma.childDevice.update({
    where: { id: device.id },
    data: { lastSeenAt: new Date(), ackedPolicyVersion: policy.version },
  });
  return policy;
};
