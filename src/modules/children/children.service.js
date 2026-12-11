// Description: Database logic for a parent's children.

import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../utils/AppError.js";

export const childFields = {
  id: true, name: true, ageGroup: true, interests: true, character: true, pointsBalance: true, createdAt: true,
};

// -> Every child endpoint goes through this: the child must belong to the parent who asks
export const getOwnChild = async (parentId, childId) => {
  const child = await prisma.child.findFirst({ where: { id: childId, parentId }, select: childFields });
  if (!child) throw new AppError(404, "CHILD_NOT_FOUND", "Child not found");
  return child;
};

export const listChildren = (parentId) =>
  prisma.child.findMany({ where: { parentId }, select: childFields, orderBy: { createdAt: "asc" } });

// -> A new child always gets its screen rules (default limits, policyVersion 1)
export const createChild = (parentId, data) =>
  prisma.child.create({
    data: {
      parentId,
      name: data.name,
      ageGroup: data.ageGroup,
      interests: data.interests ?? [],
      ...(data.character && { character: data.character }),
      rule: { create: {} },
    },
    select: childFields,
  });

// -> Delete a child (from Backend B). Its phones, rules and history go with it (cascade); a connected phone is unpaired.
export const deleteChild = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  await prisma.child.delete({ where: { id: childId } });
  return { deleted: true };
};

// -> Edit a child (only the fields sent)
export const updateChild = async (parentId, childId, data) => {
  await getOwnChild(parentId, childId);
  const child = await prisma.child.update({
    where: { id: childId },
    data: {
      ...(data.name !== undefined && { name: data.name.trim() }),
      ...(data.ageGroup !== undefined && { ageGroup: data.ageGroup }),
      ...(data.character !== undefined && { character: data.character }),
      ...(data.interests !== undefined && { interests: data.interests }),
    },
    select: childFields,
  });
  // -> The name and the hero are on the child's phone too: a new policy version makes it show them at once
  if (data.name !== undefined || data.character !== undefined)
    await prisma.screenRule.upsert({
      where: { childId },
      update: { policyVersion: { increment: 1 } },
      create: { childId, policyVersion: 2 },
    });
  return child;
};
