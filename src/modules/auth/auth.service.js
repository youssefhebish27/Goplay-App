// Description: Contains the database logic for registering a new parent.
// It checks if the email is taken, encrypts the password, and saves the user.

import { prisma } from "../../lib/prisma.js";
import bcrypt from "bcryptjs";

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