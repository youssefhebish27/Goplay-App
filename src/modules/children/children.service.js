import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../utils/AppError.js";

const safeChildSelect = {
  id: true,
  parentId: true,
  name: true,
  ageGroup: true,
  interests: true,
  character: true,
  pointsBalance: true,
  createdAt: true,
  parent: {
    select: {
      id: true,
      name: true,
      email: true,
    },
  },
};

export async function createChild(data) {
  const parent = await prisma.parent.findUnique({
    where: { id: data.parentId },
    select: { id: true },
  });

  if (!parent) {
    throw new AppError(404, "PARENT_NOT_FOUND", "Parent not found");
  }

  return prisma.child.create({
    data: {
      parentId: data.parentId,
      name: data.name,
      ageGroup: data.ageGroup,
      interests: data.interests ?? [],
      character: data.character ?? "k1_boy_yellow",
    },
    select: safeChildSelect,
  });
}

export async function listChildren({ parentId } = {}) {
  return prisma.child.findMany({
    where: parentId ? { parentId } : undefined,
    select: safeChildSelect,
    orderBy: { createdAt: "desc" },
  });
}

export async function getChildById(id) {
  const child = await prisma.child.findUnique({
    where: { id },
    select: safeChildSelect,
  });

  if (!child) {
    throw new AppError(404, "CHILD_NOT_FOUND", "Child not found");
  }

  return child;
}

export async function updateChild(id, data) {
  await getChildById(id);

  return prisma.child.update({
    where: { id },
    data,
    select: safeChildSelect,
  });
}

export async function deleteChild(id) {
  await getChildById(id);

  await prisma.child.delete({
    where: { id },
  });

  return { deleted: true };
}