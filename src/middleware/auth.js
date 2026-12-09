// Description: Checks the "Authorization: Bearer <token>" header and the caller's role.
// Parent tokens come from /auth/login ({ id }); device tokens come from /child/connect ({ sub, role: "device" }).
// A device token stops working as soon as the parent unpairs that phone (401 DEVICE_REVOKED).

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

  if (role === "device") {
    const d = await prisma.childDevice.findUnique({ where: { id: sub } });
    if (!d || d.revokedAt) throw new AppError(401, "DEVICE_REVOKED", "Phone disconnected");
    req.device = d;
  }

  req.user = { sub, role, childId: p.childId };
  next();
};

export const signDeviceToken = (device) =>
  jwt.sign({ sub: device.id, role: "device", childId: device.childId }, secret()); // no expiry: lives until unpaired

// -> /parents/:id: a parent can only reach their own account
export const ownParent = (req, _res, next) => {
  if (req.params.id !== req.user?.sub) throw new AppError(403, "FORBIDDEN", "You can only reach your own account");
  next();
};
