// Description: Database logic for the parent's own account: profile, notification settings, Parent PIN,
// where the first setup stopped, and deleting the account.
// Merged from Backend B (feature/parents-children: profile fields, notification settings, delete)
// and Backend A (PIN with bcrypt, PIN check, setup step).

import bcrypt from "bcryptjs";
import { hashPassword } from "../../utils/password.js";
import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../utils/AppError.js";
import { signParentToken } from "../../middleware/auth.js";
import { verifyGoogleIdToken } from "../../lib/google.js";

const safeParentSelect = {
  id: true,
  name: true,
  email: true,
  phone: true,
  googleId: true,
  language: true,
  kidsCallMe: true,
  notificationPrefs: true,
  pinHash: true, // only to work out hasPin, never sent
  passwordHash: true, // only to work out hasPassword, never sent
  createdAt: true,
  children: {
    select: {
      id: true,
      name: true,
      ageGroup: true,
      character: true,
      pointsBalance: true,
    },
    orderBy: { createdAt: "asc" },
  },
};

// -> Setup steps in order: PIN → CHILD → RULES → CONNECT → DONE. Worked out from the data, no extra column:
//   no PIN → PIN · no child → CHILD · a child has a connected phone → DONE
//   first child's rules never saved (policyVersion still 1) → RULES · else → CONNECT
export const setupOf = async (parent) => {
  if (!parent.pinHash) return { step: "PIN", childId: null };
  const children = await prisma.child.findMany({
    where: { parentId: parent.id },
    orderBy: { createdAt: "asc" },
    select: { id: true, rule: { select: { policyVersion: true } }, devices: { where: { revokedAt: null }, select: { id: true } } },
  });
  if (children.length === 0) return { step: "CHILD", childId: null };
  if (children.some((c) => c.devices.length > 0)) return { step: "DONE", childId: null };
  const first = children[0];
  return { step: (first.rule?.policyVersion ?? 1) <= 1 ? "RULES" : "CONNECT", childId: first.id };
};

const view = async (parent) => {
  const { pinHash, passwordHash, ...rest } = parent;
  return { ...rest, hasPin: Boolean(pinHash), hasPassword: Boolean(passwordHash), setup: await setupOf(parent) };
};

const findParent = async (id) => {
  const parent = await prisma.parent.findUnique({ where: { id }, select: safeParentSelect });
  if (!parent) throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  return parent;
};

const pinOf = async (id) => {
  const parent = await prisma.parent.findUnique({ where: { id }, select: { pinHash: true } });
  if (!parent) throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  return parent;
};

export const getParentById = async (id) => view(await findParent(id));
export const accountView = getParentById; // the "me" inside a log in answer

// -> One phone number = one account. exceptId: the parent who is changing their own number
export const phoneTaken = async (phone, exceptId) =>
  Boolean(await prisma.parent.findFirst({ where: { phone, ...(exceptId && { NOT: { id: exceptId } }) }, select: { id: true } }));

export const updateParent = async (id, data) => {
  const me = await prisma.parent.findUnique({ where: { id }, select: { phone: true } });
  if (!me) throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  // -> One phone number = one account (the phone can be added later and changed: it is the number the child calls)
  if (data.phone) {
    if (await phoneTaken(data.phone, id)) throw new AppError(409, "PHONE_EXISTS", "This phone number is already used by another account");
  }
  const parent = await prisma.parent.update({ where: { id }, data, select: safeParentSelect });
  // -> The children's phones show the number and the name to call (lock screen): send them a new policy
  if (data.phone !== undefined || data.kidsCallMe !== undefined)
    await prisma.screenRule.updateMany({ where: { child: { parentId: id } }, data: { policyVersion: { increment: 1 } } });
  return view(parent);
};

// -> Weak PINs: all the same digit (1111) or a straight run (1234, 9876)
export const isWeakPin = (pin) => {
  const d = [...pin].map(Number);
  if (d.every((x) => x === d[0])) return true;
  const up = d.every((x, i) => i === 0 || x === d[i - 1] + 1);
  const down = d.every((x, i) => i === 0 || x === d[i - 1] - 1);
  return up || down;
};

// -> Create the PIN. Changing an existing PIN needs the current one.
export const updateParentPin = async (id, { pin, currentPin }) => {
  const { pinHash } = await pinOf(id);
  if (pinHash) {
    if (!currentPin) throw new AppError(409, "PIN_EXISTS", "A PIN already exists. Send currentPin to change it");
    if (!(await bcrypt.compare(currentPin, pinHash))) throw new AppError(403, "WRONG_PIN", "The current PIN is wrong");
  }
  if (isWeakPin(pin)) throw new AppError(400, "WEAK_PIN", "Choose a PIN that is harder to guess");
  await prisma.parent.update({ where: { id }, data: { pinHash: await bcrypt.hash(pin, 10) } });
  return getParentById(id);
};

// -> Forgot PIN: prove it's the account owner (the account password, or Google for a Google account),
//    then the new PIN replaces the old one. The wrong-PIN wait is cleared.
// -> "Is it really the account owner?" The account password, or (an account with no password) the same Google account.
//    Used before things a child holding the parent's phone must not do: a new PIN, deleting the account.
const confirmOwner = async (id, { password, googleIdToken }) => {
  const p = await prisma.parent.findUnique({ where: { id }, select: { passwordHash: true, googleId: true } });
  if (!p) throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  if (password !== undefined) {
    if (!p.passwordHash) throw new AppError(409, "NO_PASSWORD", "This account logs in with Google. Confirm with Google.");
    if (!(await bcrypt.compare(password, p.passwordHash))) throw new AppError(401, "WRONG_PASSWORD", "The password is wrong");
  } else {
    const g = await verifyGoogleIdToken(googleIdToken);
    if (!p.googleId || g.googleId !== p.googleId)
      throw new AppError(403, "GOOGLE_MISMATCH", "Use the Google account you log in to GoPlay with");
  }
};

export const resetParentPin = async (id, { pin, password, googleIdToken }) => {
  await confirmOwner(id, { password, googleIdToken });
  if (isWeakPin(pin)) throw new AppError(400, "WEAK_PIN", "Choose a PIN that is harder to guess");
  await prisma.parent.update({ where: { id }, data: { pinHash: await bcrypt.hash(pin, 10) } });
  pinFails.delete(id);
  return getParentById(id);
};

// -> Leave Child Mode: check the PIN. 3 wrong tries → wait 1 minute (kept in memory per parent).
const PIN_TRIES = 3;
const PIN_WAIT_SEC = 60;
const pinFails = new Map(); // parentId → { count, lockedUntil }

export const verifyParentPin = async (id, { pin }) => {
  const { pinHash } = await pinOf(id);
  if (!pinHash) throw new AppError(409, "PIN_NOT_SET", "Create a Parent PIN first");
  const f = pinFails.get(id) ?? { count: 0, lockedUntil: 0 };
  if (f.lockedUntil > Date.now()) {
    throw new AppError(429, "PIN_LOCKED", "Too many wrong PINs. Wait a minute.", {
      retryAfterSec: Math.ceil((f.lockedUntil - Date.now()) / 1000),
    });
  }
  if (await bcrypt.compare(pin, pinHash)) {
    pinFails.delete(id);
    return { ok: true };
  }
  f.count += 1;
  if (f.count >= PIN_TRIES) {
    pinFails.set(id, { count: 0, lockedUntil: Date.now() + PIN_WAIT_SEC * 1000 });
    throw new AppError(429, "PIN_LOCKED", "Too many wrong PINs. Wait a minute.", { retryAfterSec: PIN_WAIT_SEC });
  }
  pinFails.set(id, f);
  throw new AppError(401, "PIN_WRONG", "Wrong PIN", { triesLeft: PIN_TRIES - f.count });
};

// -> Delete the account, after the password (or Google) again. Children, phones, rewards and notifications
//    go with it (cascade). The children's phones get 401 at their next sync and let go of the controls.
export const deleteParent = async (id, proof) => {
  await confirmOwner(id, proof);
  await prisma.parent.delete({ where: { id } });
  return { deleted: true };
};

// -> A Google-only account adds a password, after confirming with the same Google account (a child holding the
//    parent's phone can't). Like a password change: the other phones are logged out, this one gets a new token.
export const setPassword = async (id, { newPassword, googleIdToken }) => {
  const p = await prisma.parent.findUnique({ where: { id }, select: { passwordHash: true } });
  if (!p) throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  if (p.passwordHash) throw new AppError(409, "HAS_PASSWORD", "This account already has a password. Change it instead.");
  await confirmOwner(id, { googleIdToken });
  const [updated] = await prisma.$transaction([
    prisma.parent.update({ where: { id }, data: { passwordHash: await hashPassword(newPassword) }, select: { id: true, passwordHash: true } }),
    prisma.refreshToken.deleteMany({ where: { parentId: id } }),
  ]);
  return { ok: true, token: signParentToken(updated) };
};

// -> P-27 Change password. The old tokens stop (TOKEN_REVOKED) on every phone, so this phone
//    gets a fresh token back and stays logged in. A Google-only account has no password to change.
export const changePassword = async (id, { currentPassword, newPassword }) => {
  const p = await prisma.parent.findUnique({ where: { id }, select: { id: true, passwordHash: true } });
  if (!p) throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  if (!p.passwordHash) throw new AppError(409, "NO_PASSWORD", "This account logs in with Google. It has no password.");
  if (!(await bcrypt.compare(currentPassword, p.passwordHash)))
    throw new AppError(403, "WRONG_PASSWORD", "The current password is wrong");
  const passwordHash = await hashPassword(newPassword);
  const [updated] = await prisma.$transaction([
    prisma.parent.update({ where: { id }, data: { passwordHash }, select: { id: true, passwordHash: true } }),
    prisma.refreshToken.deleteMany({ where: { parentId: id } }),
  ]);
  return { ok: true, token: signParentToken(updated) };
};
