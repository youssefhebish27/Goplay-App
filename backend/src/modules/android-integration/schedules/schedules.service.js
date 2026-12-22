// Description: The child's schedules (P-17): Bedtime, School and any the parent adds. Every change
// is +1 policy version, so the child's phone locks and opens on the new times after its next sync.

import { prisma } from "../../../lib/prisma.js";
import { AppError } from "../../../utils/AppError.js";
import { scheduleActiveNow } from "../../../utils/time.js";
import { getOwnChild } from "../../children/children.service.js";
import { policyChanged } from "../screen-time/screen-time.service.js";

const MAX_SCHEDULES = 6;
const fields = { id: true, name: true, icon: true, days: true, start: true, end: true, enabled: true };

// -> The parent opened the phone during this schedule, then switched it off, moved it or removed it: that opening
// is over. Without this, switching it on again left the phone open until the old time. A new name changes nothing.
const same = (v) => String(Array.isArray(v) ? [...v].sort() : v); // the days, in any order
const endsOpening = (old, data) =>
  old.enabled && scheduleActiveNow(old) &&
  ["enabled", "start", "end", "days"].some((k) => data[k] !== undefined && same(data[k]) !== same(old[k]));

const ownSchedule = async (parentId, childId, scheduleId) => {
  await getOwnChild(parentId, childId);
  const s = await prisma.schedule.findFirst({ where: { id: scheduleId, childId }, select: fields });
  if (!s) throw new AppError(404, "SCHEDULE_NOT_FOUND", "Schedule not found");
  return s;
};

export const list = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  return prisma.schedule.findMany({ where: { childId }, select: fields, orderBy: { start: "asc" } });
};

export const create = async (parentId, childId, data) => {
  await getOwnChild(parentId, childId);
  if ((await prisma.schedule.count({ where: { childId } })) >= MAX_SCHEDULES)
    throw new AppError(409, "TOO_MANY_SCHEDULES", `Up to ${MAX_SCHEDULES} schedules`);
  const s = await prisma.schedule.create({ data: { ...data, childId }, select: fields });
  await policyChanged(childId);
  return s;
};

export const update = async (parentId, childId, scheduleId, data) => {
  const old = await ownSchedule(parentId, childId, scheduleId);
  if ((data.start ?? old.start) === (data.end ?? old.end))
    throw new AppError(400, "VALIDATION_ERROR", "Start and end can't be the same");
  const s = await prisma.schedule.update({ where: { id: scheduleId }, data, select: fields });
  await policyChanged(childId, { closeOpening: endsOpening(old, data) });
  return s;
};

export const remove = async (parentId, childId, scheduleId) => {
  const old = await ownSchedule(parentId, childId, scheduleId);
  await prisma.schedule.delete({ where: { id: scheduleId } });
  await policyChanged(childId, { closeOpening: endsOpening(old, { enabled: false }) });
};
