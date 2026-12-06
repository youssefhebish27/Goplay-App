import crypto from "node:crypto";
import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../utils/AppError.js";

const safeParentSelect = {
  id: true,
  name: true,
  email: true,
  phone: true,
  googleId: true,
  language: true,
  kidsCallMe: true,
  notificationPrefs: true,
  createdAt: true,
  children: {
    select: {
      id: true,
      name: true,
      ageGroup: true,
      character: true,
      pointsBalance: true,
    },
  },
};

function hashPin(pin) {
  return crypto.createHash("sha256").update(pin).digest("hex");
}

export async function createParent(data) {
  const existing = await prisma.parent.findUnique({
    where: { email: data.email },
  });

  if (existing) {
    throw new AppError(409, "EMAIL_EXISTS", "A parent with this email already exists");
  }

  return prisma.parent.create({
    data: {
      name: data.name,
      email: data.email,
      phone: data.phone ?? null,
      language: data.language ?? "AR",
      kidsCallMe: data.kidsCallMe ?? null,
      notificationPrefs: data.notificationPrefs ?? {
        reviews: true,
        rewards: true,
        locks: true,
        dailySummary: true,
      },
    },
    select: safeParentSelect,
  });
}

export async function listParents() {
  return prisma.parent.findMany({
    select: safeParentSelect,
    orderBy: { createdAt: "desc" },
  });
}

export async function getParentById(id) {
  const parent = await prisma.parent.findUnique({
    where: { id },
    select: safeParentSelect,
  });

  if (!parent) {
    throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  }

  return parent;
}

export async function updateParent(id, data) {
  await getParentById(id);

  return prisma.parent.update({
    where: { id },
    data,
    select: safeParentSelect,
  });
}

export async function updateParentPin(id, pin) {
  await getParentById(id);

  await prisma.parent.update({
    where: { id },
    data: { pinHash: hashPin(pin) },
  });

  return { updated: true };
}

export async function deleteParent(id) {
  await getParentById(id);

  await prisma.parent.delete({
    where: { id },
  });

  return { deleted: true };
}