// Description: The child's phone (ChildDevice): list it for the parent, and unpair it.

import { verifyParentPin } from "../../parents/parents.service.js";
import { prisma } from "../../../lib/prisma.js";
import { notifyAboutChild } from "../../notifications/notify.js";
import { policyChanged } from "../screen-time/screen-time.service.js";
import { AppError } from "../../../utils/AppError.js";
import { getOwnChild } from "../../children/children.service.js";

// -> Only the fields the parent app needs (never the FCM token)
export const deviceView = (d) => ({
  id: d.id,
  model: d.model,
  androidVersion: d.androidVersion,
  protectionOk: d.protectionOk,
  missingPermissions: d.missingPermissions,
  protectionOffSince: d.protectionOffSince,
  ackedPolicyVersion: d.ackedPolicyVersion,
  lastSeenAt: d.lastSeenAt,
  pairedAt: d.pairedAt,
});

// -> A child has at most one connected phone
export const activeDevice = (childId) =>
  prisma.childDevice.findFirst({ where: { childId, revokedAt: null }, orderBy: { pairedAt: "desc" } });

// -> P-11 polls this every 3 s: empty until the child phone connects
export const listDevices = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  const devices = await prisma.childDevice.findMany({
    where: { childId, revokedAt: null },
    orderBy: { pairedAt: "desc" },
  });
  return devices.map(deviceView);
};

// -> P-30 unpair: the phone's token stops working (401 DEVICE_REVOKED)
export const unpair = async (parentId, deviceId) => {
  const d = await prisma.childDevice.findFirst({
    where: { id: deviceId, revokedAt: null, child: { parentId } },
  });
  if (!d) throw new AppError(404, "DEVICE_NOT_FOUND", "Device not found");
  await prisma.childDevice.update({ where: { id: d.id }, data: { revokedAt: new Date() } });
};

// -> The permissions GoPlay needs: the lock's three, the time warnings, and "can't be removed" (device admin,
//    which also keeps "Force stop" switched off). "battery" (Keep GoPlay running) is asked once in setup,
//    but phones like MIUI switch it off again by themselves, and the lock keeps working, so it doesn't count here.
const REQUIRED = ["accessibility", "usage", "overlay"];
const ALSO = ["notifications", "admin"]; // optional in the request: an old app may not send them

// -> C-02 / Kotlin: the phone reports its permissions; anything required missing → not protected (BR-19)
export const reportProtection = async (device, perms) => {
  const missing = [...REQUIRED.filter((k) => perms[k] !== true), ...ALSO.filter((k) => perms[k] === false)];
  const ok = missing.length === 0;
  // The phone can report twice at the same moment (the app and its guard): only the one that really makes the
  // change tells the parent, so there is never a double notification.
  for (let before = device, i = 0; i < 3; i++) {
    const { count } = await prisma.childDevice.updateMany({
      where: { id: device.id, protectionOk: before.protectionOk, missingPermissions: { equals: before.missingPermissions } },
      data: {
        protectionOk: ok, missingPermissions: missing, lastSeenAt: new Date(),
        protectionOffSince: ok ? null : (before.protectionOffSince ?? new Date()),
      },
    });
    if (count) { device = before; break; }
    before = await prisma.childDevice.findUnique({ where: { id: device.id } });
    if (!before) break;
    device = before;
  }
  // -> Tell the parent only what is new (not on every report, and not while the phone is still being set up)
  const isNew = missing.filter((k) => !device.missingPermissions.includes(k));
  const settingUp = !device.protectionOk && device.missingPermissions.length === 0;
  if (isNew.length && !settingUp) await notifyAboutChild(device.childId, "PROTECTION_OFF", { missing: isNew });
  if (!device.protectionOk && ok) await notifyAboutChild(device.childId, "PROTECTION_ON");
  return { protectionOk: ok, missing };
};

// -> The child picks their own hero (from their phone, device token)
export const setCharacter = async (childId, character) => {
  const child = await prisma.child.update({ where: { id: childId }, data: { character }, select: { id: true, name: true, character: true } });
  await policyChanged(childId); // the lock screen shows the new hero after the next sync
  return child;
};

// -> POST /child/verify-pin: the Parent PIN typed on the child's phone
export const verifyChildPin = async (childId, pin) => {
  const child = await prisma.child.findUnique({ where: { id: childId }, select: { parentId: true } });
  if (!child) throw new AppError(404, "CHILD_NOT_FOUND", "Child not found");
  return verifyParentPin(child.parentId, { pin });
};

// -> POST /child/disconnect: the parent types the Parent PIN on the child's phone and disconnects it there.
//    The phone stops being watched at once, and the parent's app hears it (no more "Open · Lock now" for a phone
//    that left). Same PIN rules (5 wrong tries lock it for a while).
export const disconnectFromPhone = async (device, pin) => {
  await verifyChildPin(device.childId, pin);
  await prisma.childDevice.update({ where: { id: device.id }, data: { revokedAt: new Date() } });
  await notifyAboutChild(device.childId, "DEVICE_DISCONNECTED", { model: device.model });
};
