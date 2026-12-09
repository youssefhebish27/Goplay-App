// Description: Checks the "Authorization: Bearer <token>" header and the caller's role.
// Parent tokens come from log in ({ id, pv }); device tokens come from /child/connect ({ sub, role: "device" }).
// A parent token stops working as soon as the password changes (401 TOKEN_REVOKED).
// A device token stops working as soon as the parent unpairs that phone (401 DEVICE_REVOKED).

import crypto from "node:crypto";
import jwt from "jsonwebtoken";
import { prisma } from "../lib/prisma.js";
import { AppError } from "../utils/AppError.js";

const secret = () => process.env.JWT_SECRET || "default_secret_key"; // same secret the auth module signs with

export const auth = (...roles) => async (req, _res, next) => {
  const token = req.headers.authorization?.replace("Bearer ", "");
  if (!token) throw new AppError(401, "UNAUTHORIZED", "Missing token");

  let p;
  try {
    p = jwt.verify(token, secret());
  } catch (e) {
    throw new AppError(401, e.name === "TokenExpiredError" ? "TOKEN_EXPIRED" : "UNAUTHORIZED", "Bad token");
  }

  // -> Login tokens only carry { id }: they are parent tokens
  const role = p.role ?? "parent";
  const sub = p.sub ?? p.id;
  if (!roles.includes(role)) throw new AppError(403, "FORBIDDEN", "Wrong role");

  if (role === "parent") {
    const parent = await prisma.parent.findUnique({ where: { id: sub }, select: { passwordHash: true } });
    if (!parent) throw new AppError(401, "UNAUTHORIZED", "This account no longer exists");
    if (p.pv !== passwordStamp(parent.passwordHash)) {
      throw new AppError(401, "TOKEN_REVOKED", "The password was changed. Log in again.");
    }
  }

  if (role === "device") {
    const d = await prisma.childDevice.findUnique({ where: { id: sub } });
    if (!d || d.revokedAt) throw new AppError(401, "DEVICE_REVOKED", "Phone disconnected");
    req.device = d;
  }

  req.user = { sub, role, childId: p.childId };
  next();
};

// -> A short stamp of the current password. A new password → a new stamp → every old token is refused.
//    (Google-only accounts have no password, so their stamp stays the same.)
export const passwordStamp = (passwordHash) =>
  crypto.createHmac("sha256", secret()).update(passwordHash ?? "no-password").digest("hex").slice(0, 16);

// -> The parent's login token, valid for 7 days
export const signParentToken = (parent) =>
  jwt.sign({ id: parent.id, pv: passwordStamp(parent.passwordHash) }, secret(), { expiresIn: "7d" });

export const signDeviceToken = (device) =>
  jwt.sign({ sub: device.id, role: "device", childId: device.childId }, secret()); // no expiry: lives until unpaired

// -> /parents/:id: a parent can only reach their own account
export const ownParent = (req, _res, next) => {
  if (req.params.id !== req.user?.sub) throw new AppError(403, "FORBIDDEN", "You can only reach your own account");
  next();
};
