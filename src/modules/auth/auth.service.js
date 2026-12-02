// Description: Contains the database logic for registering a new parent.
// It checks if the email is taken, encrypts the password, and saves the user.

import { prisma } from "../../lib/prisma.js";
import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";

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
  const user = await prisma.parent.findUnique({
    where: { email: data.email },
  });

  // -> Step 2: Throw a custom error if the email is not found
  if (!user) {
    throw new Error("USER_NOT_FOUND");
  }

  // -> Step 3: Compare the provided password with the hashed password
  const isPasswordValid = await bcrypt.compare(data.password, user.passwordHash);

  // -> Step 4: Throw an error if the password is wrong
  if (!isPasswordValid) {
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