// Description: Contains the database logic for registering a new parent.
// It checks if the email is taken, encrypts the password, and saves the user.

import { prisma } from "../../lib/prisma.js";
import bcrypt from "bcryptjs";
import { hashPassword } from "../../utils/password.js";
import crypto from "node:crypto";
import { AppError } from "../../utils/AppError.js";
import { sendMail } from "../../lib/mailer.js";
import { signParentToken } from "../../middleware/auth.js";
import { verifyGoogleIdToken } from "../../lib/google.js";
import { resetPasswordEmail } from "./emails/resetPasswordEmail.js";
import { accountView, phoneTaken } from "../parents/parents.service.js";

// -> Emails are saved as typed at sign-up, so look them up without caring about capital letters
const findByEmail = (email) =>
  prisma.parent.findFirst({ where: { email: { equals: email.trim(), mode: "insensitive" } } });

// -> The answer to every log in: the token, the safe user data (never the password or PIN hash), and "me" = the same
//    as GET /parents/:id, so the app opens the right screen without asking again
const session = async (user) => {
  const { passwordHash, pinHash, ...userData } = user;
  return { user: userData, token: signParentToken(user), me: await accountView(user.id) };
};

export const registerParent = async (data) => {
  // -> Step 1: Search if the email already exists in the database
  const [existingParent, taken] = await Promise.all([
    findByEmail(data.email),
    data.phone ? phoneTaken(data.phone) : false,
  ]);

  // -> Step 2: Stop and throw a custom error if the email is already used
  if (existingParent) {
    throw new Error("EMAIL_EXISTS"); 
  }
  if (taken) throw new AppError(409, "PHONE_EXISTS", "This phone number is already used by another account");

  // -> Step 3: Encrypt the password using bcrypt for security
  const hashedPassword = await hashPassword(data.password);

  // -> Step 4: Create the new parent and return safe data (excluding password)
  const newParent = await prisma.parent.create({
    data: {
      name: data.name,
      email: data.email,
      passwordHash: hashedPassword,
      ...(data.phone && { phone: data.phone }),
      ...(data.language && { language: data.language }),
    },
    select: {
      id: true,
      name: true,
      email: true,
      createdAt: true,
    },
  }).catch((e) => {
    throw e.code === "P2002" ? new Error("EMAIL_EXISTS") : e; // two taps at the same moment: the second one
  });

  // -> Step 5: Log the parent in right away: the app needs no second request (and no second slow password check)
  return { ...newParent, token: signParentToken({ id: newParent.id, passwordHash: hashedPassword }) };
};

// Description: Database logic for logging in a parent.
// Finds user by email, verifies password, and generates a JWT token.

export const loginParent = async (data) => {
  // -> Step 1: Find the parent by email in the database
  const user = await findByEmail(data.email);

  // -> Step 2-4: Unknown email, a Google-only account (no password) or a wrong password all give
  //    the same answer (P-01y): we never say which one is wrong, so nobody can test which emails have an account
  if (!user || !user.passwordHash || !(await bcrypt.compare(data.password, user.passwordHash))) {
    throw new Error("INVALID_CREDENTIALS");
  }

  // -> Step 5: A JWT token valid for 7 days (it stops working if the password changes) + the account
  return session(user);
};

// Description: Log in with Google. The ID token is checked with Google first (lib/google.js),
// and the email, name and Google id come from Google's answer, never from the request body.
// First time → a new account. Same email as a password account → that account, now linked to Google.

export const googleAuthParent = async ({ idToken }) => {
  const g = await verifyGoogleIdToken(idToken);
  let user = await findByEmail(g.email);

  if (!user) {
    user = await prisma.parent.create({ data: { name: g.name, email: g.email, googleId: g.googleId } });
  } else if (user.googleId && user.googleId !== g.googleId) {
    // -> This email is already linked to a different Google account
    throw new AppError(401, "GOOGLE_TOKEN_INVALID", "The Google sign-in is not valid. Try again.");
  } else if (!user.googleId) {
    user = await prisma.parent.update({ where: { id: user.id }, data: { googleId: g.googleId } });
  }

  return session(user);
};

// Description: A fresh 7-day token for a parent who already has a working one.
// The route checks the current token first (auth("parent")), so an email alone is never enough.

export const generateRefreshToken = async (parentId) => {
  const user = await prisma.parent.findUnique({ where: { id: parentId }, select: { id: true, passwordHash: true } });
  if (!user) throw new Error("USER_NOT_FOUND");
  return { token: signParentToken(user) };
};

// ==========================================
// Forgot password (P-03 → P-04 → P-04m → P-05)
// ==========================================

const RESET_MINUTES = 15;
const sha256 = (s) => crypto.createHash("sha256").update(s).digest("hex");

// Description: P-03 "Send Reset Link". Always the same answer, even for unknown emails, so nobody can learn which
// emails have an account. The link is made and sent after the answer (not awaited), so the time of the answer does not
// tell either.
export const forgotPassword = async ({ email }, linkBase) => {
  const parent = await findByEmail(email);
  if (parent) sendResetLink(parent, linkBase).catch((e) => console.error(`[reset] could not make the link: ${e.message}`));
};

// -> A new link cancels the old ones. The email holds a link to GET /auth/reset-link?token=… (opens the app).
const sendResetLink = async (parent, linkBase) => {
  await prisma.passwordResetToken.updateMany({
    where: { parentId: parent.id, usedAt: null },
    data: { usedAt: new Date() },
  });
  const token = crypto.randomBytes(32).toString("base64url");
  await prisma.passwordResetToken.create({
    data: {
      parentId: parent.id,
      tokenHash: sha256(token), // only the hash is saved: a database leak can't reset passwords
      expiresAt: new Date(Date.now() + RESET_MINUTES * 60 * 1000),
    },
  });
  const link = `${linkBase}/api/v1/auth/reset-link?token=${token}`;
  const mail = resetPasswordEmail({ name: parent.name, email: parent.email, link, minutes: RESET_MINUTES });
  await sendMail({ to: parent.email, ...mail, devLink: link });
};

// -> The reset link must exist, be unused and younger than 15 minutes
const validReset = async (token) => {
  const row = await prisma.passwordResetToken.findUnique({
    where: { tokenHash: sha256(String(token)) },
    include: { parent: { select: { email: true } } },
  });
  const state = resetState(row);
  if (state === "used") throw new AppError(400, "RESET_LINK_USED", "This link was already used. Log in with your new password.");
  if (state !== "ok") throw new AppError(400, "RESET_LINK_INVALID", "This link has expired. Ask for a new one.");
  return row;
};

// ok · used (the password was already changed with it, or a newer link was asked for) · expired
const resetState = (row) => {
  if (!row) return "expired";
  if (row.usedAt) return "used";
  return row.expiresAt < new Date() ? "expired" : "ok";
};

// For the web page behind the email button: say "already used" / "expired" there, instead of opening the app.
export const resetLinkState = async (token) =>
  resetState(token ? await prisma.passwordResetToken.findUnique({ where: { tokenHash: sha256(String(token)) } }) : null);

// Description: The app opens P-05 from the link: check it first, so an old link shows P-05x at once.
export const checkResetToken = async ({ token }) => {
  const row = await validReset(token);
  return { ok: true, email: row.parent.email };
};

// Description: P-05 "Save password". Uses the link up and logs out the other phones (P-01e):
// the new password changes the token stamp, so every old token gets 401 TOKEN_REVOKED.
export const resetPassword = async ({ token, newPassword }) => {
  const row = await validReset(token);
  await prisma.$transaction([
    prisma.passwordResetToken.update({ where: { id: row.id }, data: { usedAt: new Date() } }),
    prisma.parent.update({ where: { id: row.parentId }, data: { passwordHash: await hashPassword(newPassword) } }),
    prisma.refreshToken.deleteMany({ where: { parentId: row.parentId } }),
  ]);
  return { ok: true, email: row.parent.email };
};
