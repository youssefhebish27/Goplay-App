// Description: Pairing a child phone: the parent makes a 6-digit code (P-11),
// the child phone sends it back (C-01) and gets its own device token.

import { randomInt } from "node:crypto";
import { notifyAboutChild } from "../../notifications/notify.js";
import { prisma } from "../../../lib/prisma.js";
import { AppError } from "../../../utils/AppError.js";
import { signDeviceToken } from "../../../middleware/auth.js";
import { getOwnChild, childFields } from "../../children/children.service.js";
import { activeDevice } from "../devices/devices.service.js";
import { buildPolicy, policyChanged } from "../screen-time/screen-time.service.js";

const CODE_MINUTES = 5;

// -> P-11 a new code; older codes of this child stop working
export const createCode = async (parentId, childId) => {
  const [, device] = await Promise.all([getOwnChild(parentId, childId), activeDevice(childId)]);
  if (device) throw new AppError(409, "DEVICE_ALREADY_PAIRED", "This child already has a phone");

  await prisma.pairingCode.deleteMany({ where: { childId, usedAt: null } });

  // -> 6 digits that no other live code is using
  let code;
  do {
    code = String(randomInt(0, 1_000_000)).padStart(6, "0");
  } while (await prisma.pairingCode.findFirst({ where: { code, usedAt: null, expiresAt: { gt: new Date() } } }));

  const expiresAt = new Date(Date.now() + CODE_MINUTES * 60_000);
  await prisma.pairingCode.create({ data: { childId, code, expiresAt } });
  return { code, qr: `goplay://pair?code=${code}`, expiresAt };
};

// -> C-01 the child phone joins
export const connect = async ({ code, model, androidVersion, fcmToken }) => {
  const row = await prisma.pairingCode.findFirst({ where: { code, usedAt: null }, orderBy: { expiresAt: "desc" } });
  if (!row) throw new AppError(400, "CODE_INVALID", "This code is not right");
  if (row.expiresAt <= new Date()) throw new AppError(400, "CODE_EXPIRED", "This code has expired");
  if (await activeDevice(row.childId)) throw new AppError(409, "DEVICE_ALREADY_PAIRED", "This child already has a phone");

  // -> Use the code and add the phone together, so a code works only once
  const device = await prisma.$transaction(async (tx) => {
    const used = await tx.pairingCode.updateMany({ where: { id: row.id, usedAt: null }, data: { usedAt: new Date() } });
    if (used.count === 0) throw new AppError(400, "CODE_INVALID", "This code is not right");
    return tx.childDevice.create({
      data: { childId: row.childId, model, androidVersion, fcmToken, lastSeenAt: new Date() },
    });
  });

  // -> The parent's screen hears it at once (live) while the child's answer is being made
  const told = notifyAboutChild(row.childId, "DEVICE_CONNECTED", { model });
  await policyChanged(row.childId);
  const [child, policy] = await Promise.all([
    prisma.child.findUnique({ where: { id: row.childId }, select: childFields }),
    buildPolicy(row.childId),
  ]);
  await Promise.all([
    told,
    prisma.childDevice.update({ where: { id: device.id }, data: { ackedPolicyVersion: policy.version } }),
  ]);

  return { deviceToken: signDeviceToken(device), deviceId: device.id, child, policy };
};
