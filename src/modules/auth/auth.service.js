// Description: Contains the database logic for registering a new parent.
// It checks if the email is taken, encrypts the password, and saves the user.

import { prisma } from "../../lib/prisma.js";
import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";
import crypto from "node:crypto";
import { AppError } from "../../utils/AppError.js";
import { sendMail } from "../../lib/mailer.js";
import { resetPasswordEmail } from "./emails/resetPasswordEmail.js";

// -> Emails are saved as typed at sign-up, so look them up without caring about capital letters
const findByEmail = (email) =>
  prisma.parent.findFirst({ where: { email: { equals: email.trim(), mode: "insensitive" } } });

export const registerParent = async (data) => {
  // -> Step 1: Search if the email already exists in the database
  const existingParent = await prisma.parent.findUnique({
    where: { email: data.email },
  });

  // -> Step 2: Stop and throw a custom error if the email is already used
  if (existingParent) {
    throw new Error("EMAIL_EXISTS"); 
  }

  // -> Step 3: Encrypt the password using bcrypt for security
  const hashedPassword = await bcrypt.hash(data.password, 12);

  // -> Step 4: Create the new parent and return safe data (excluding password)
  const newParent = await prisma.parent.create({
    data: {
      name: data.name,
      email: data.email,
      passwordHash: hashedPassword,
    },
    select: {
      id: true,
      name: true,
      email: true,
      createdAt: true,
    },
  });

  return newParent;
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

  // -> Step 5: Generate a JWT token valid for 7 days
  const token = jwt.sign(
    { id: user.id },
    process.env.JWT_SECRET || "default_secret_key",
    { expiresIn: "7d" }
  );

  // -> Step 6: Remove the password from the user object for security
  const { passwordHash, ...userData } = user;

  // -> Step 7: Return the safe user data and the token
  return { user: userData, token };
};

// Description: Database logic for Google Authentication.
// It creates a new user if they don't exist, or logs them in if they do.

export const googleAuthParent = async (data) => {
  // -> Step 1: Check if the user already exists by their email
  let user = await prisma.parent.findUnique({
    where: { email: data.email },
  });

  // -> Step 2: If the user does not exist, create a new account without a password
  if (!user) {
    user = await prisma.parent.create({
      data: {
        name: data.name,
        email: data.email,
        googleId: data.googleId,
      },
    });
  } 
  // -> Step 3: If user exists but hasn't linked Google yet, update their account
  else if (!user.googleId) {
    user = await prisma.parent.update({
      where: { email: data.email },
      data: { googleId: data.googleId },
    });
  }

  // -> Step 4: Generate a JWT token valid for 7 days
  const token = jwt.sign(
    { id: user.id },
    process.env.JWT_SECRET || "default_secret_key",
    { expiresIn: "7d" }
  );

  // -> Step 5: Remove passwordHash (if any) before returning the user object
  const { passwordHash, ...userData } = user;

  // -> Step 6: Return the safe user data and the token
  return { user: userData, token };
};

// Description: Database logic for generating a new JWT token.
// It checks if the user exists before issuing a fresh token.

export const generateRefreshToken = async (data) => {
  // -> Step 1: Verify the user still exists in our database
  const user = await prisma.parent.findUnique({
    where: { email: data.email },
  });

  // -> Step 2: If the user was deleted or doesn't exist, deny the request
  if (!user) {
    throw new Error("USER_NOT_FOUND");
  }

  // -> Step 3: Issue a fresh JWT token valid for another 7 days
  const newToken = jwt.sign(
    { id: user.id },
    process.env.JWT_SECRET || "default_secret_key",
    { expiresIn: "7d" }
  );

  return { token: newToken };
};

// ==========================================
// Forgot password (P-03 → P-04 → P-04m → P-05)
// ==========================================

const RESET_MINUTES = 15;
const sha256 = (s) => crypto.createHash("sha256").update(s).digest("hex");

// Description: P-03 "Send Reset Link". Always the same answer, even for unknown emails (privacy).
// A new link cancels the old ones. The email holds a link to GET /auth/reset-link?token=… (opens the app).
export const forgotPassword = async ({ email }, linkBase) => {
  const parent = await findByEmail(email);
  if (!parent) {
    console.log(`[reset] no account for ${email} — nothing sent`);
    return;
  }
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
  if (!row || row.usedAt || row.expiresAt < new Date()) {
    throw new AppError(400, "RESET_LINK_INVALID", "This link has expired. Ask for a new one.");
  }
  return row;
};

// Description: The app opens P-05 from the link: check it first, so an old link shows P-05x at once.
export const checkResetToken = async ({ token }) => {
  const row = await validReset(token);
  return { ok: true, email: row.parent.email };
};

// Description: P-05 "Save password". Uses the link up and logs out the other phones (P-01e).
export const resetPassword = async ({ token, newPassword }) => {
  const row = await validReset(token);
  await prisma.$transaction([
    prisma.passwordResetToken.update({ where: { id: row.id }, data: { usedAt: new Date() } }),
    prisma.parent.update({ where: { id: row.parentId }, data: { passwordHash: await bcrypt.hash(newPassword, 12) } }),
    prisma.refreshToken.deleteMany({ where: { parentId: row.parentId } }),
  ]);
  return { ok: true, email: row.parent.email };
};
