// Description: Database logic for the parent's own account: profile, Parent PIN,
// and where the first setup stopped (so the app opens the same step next time).

import bcrypt from "bcryptjs";
import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../utils/AppError.js";

// -> Setup steps in order: PIN (P-06) → CHILD (P-07) → RULES (P-08) → CONNECT (P-11) → DONE (P-13)
// Worked out from the data, no extra column:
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

const view = async (parent) => ({
  id: parent.id,
  name: parent.name,
  email: parent.email,
  phone: parent.phone,
  kidsCallMe: parent.kidsCallMe,
  language: parent.language,
  hasPin: Boolean(parent.pinHash),
  createdAt: parent.createdAt,
  setup: await setupOf(parent),
});

const findParent = async (id) => {
  const parent = await prisma.parent.findUnique({ where: { id } });
  if (!parent) throw new AppError(401, "UNAUTHORIZED", "Account not found");
  return parent;
};

export const getMe = async (id) => view(await findParent(id));

export const updateMe = async (id, data) => {
  await findParent(id);
  // -> One phone number = one account
  if (data.phone) {
    const other = await prisma.parent.findFirst({ where: { phone: data.phone, NOT: { id } }, select: { id: true } });
    if (other) throw new AppError(409, "PHONE_EXISTS", "This phone number is already used by another account");
  }
  const parent = await prisma.parent.update({
    where: { id },
    data: {
      ...(data.phone !== undefined && { phone: data.phone }),
      ...(data.kidsCallMe !== undefined && { kidsCallMe: data.kidsCallMe }),
      ...(data.language !== undefined && { language: data.language }),
    },
  });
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

// -> P-06 / P-06c create the PIN. Changing an existing PIN needs the current one (P-31p).
export const setPin = async (id, { pin, currentPin }) => {
  const parent = await findParent(id);
  if (parent.pinHash) {
    if (!currentPin) throw new AppError(409, "PIN_EXISTS", "A PIN already exists. Send currentPin to change it");
    if (!(await bcrypt.compare(currentPin, parent.pinHash))) throw new AppError(403, "WRONG_PIN", "The current PIN is wrong");
  }
  if (isWeakPin(pin)) throw new AppError(400, "WEAK_PIN", "Choose a PIN that is harder to guess");
  const updated = await prisma.parent.update({ where: { id }, data: { pinHash: await bcrypt.hash(pin, 10) } });
  return view(updated);
};

// -> C-20 Leave Child Mode: check the PIN. 3 wrong tries → the pad waits 1 minute (kept in memory per parent).
const PIN_TRIES = 3;
const PIN_WAIT_SEC = 60;
const pinFails = new Map(); // parentId → { count, lockedUntil }

export const verifyPin = async (id, { pin }) => {
  const parent = await findParent(id);
  if (!parent.pinHash) throw new AppError(409, "PIN_NOT_SET", "Create a Parent PIN first");
  const f = pinFails.get(id) ?? { count: 0, lockedUntil: 0 };
  if (f.lockedUntil > Date.now()) {
    throw new AppError(429, "PIN_LOCKED", "Too many wrong PINs. Wait a minute.", {
      retryAfterSec: Math.ceil((f.lockedUntil - Date.now()) / 1000),
    });
  }
  if (await bcrypt.compare(pin, parent.pinHash)) {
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
