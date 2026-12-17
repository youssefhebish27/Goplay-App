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

// -> What the kids call the parent ("Mum"): one name for all the children. Their phones show it → +1 policy version.
const saveKidsCallMe = async (parentId, kidsCallMe) => {
  const changed = await prisma.parent.updateMany({
    where: { id: parentId, OR: [{ kidsCallMe: null }, { kidsCallMe: { not: kidsCallMe } }] },
    data: { kidsCallMe },
  });
  if (changed.count)
    await prisma.screenRule.updateMany({ where: { child: { parentId } }, data: { policyVersion: { increment: 1 } } });
};

const limitsOf = ({ schoolDayLimitMin, weekendLimitMin }) => ({ schoolDayLimitMin, weekendLimitMin });

// -> A new child always gets its screen rules (the limits sent, or the defaults with policyVersion 1 = "not chosen yet")
export const createChild = async (parentId, data) => {
  if (data.kidsCallMe !== undefined) await saveKidsCallMe(parentId, data.kidsCallMe);
  return prisma.child.create({
    data: {
      parentId,
      name: data.name,
      ageGroup: data.ageGroup,
      interests: data.interests ?? [],
      ...(data.character && { character: data.character }),
      rule: { create: data.rules ? { ...limitsOf(data.rules), policyVersion: 2 } : {} },
    },
    select: childFields,
  });
};

// -> Delete a child (from Backend B). Its phones, rules and history go with it (cascade); a connected phone is unpaired.
export const deleteChild = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  await prisma.child.delete({ where: { id: childId } });
  return { deleted: true };
};

// -> Edit a child (only the fields sent)
export const updateChild = async (parentId, childId, data) => {
  await getOwnChild(parentId, childId);
  if (data.kidsCallMe !== undefined) await saveKidsCallMe(parentId, data.kidsCallMe);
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
  //    (the same for new daily limits)
  if (data.name !== undefined || data.character !== undefined || data.rules)
    await prisma.screenRule.upsert({
      where: { childId },
      update: { ...(data.rules && limitsOf(data.rules)), policyVersion: { increment: 1 } },
      create: { childId, ...(data.rules && limitsOf(data.rules)), policyVersion: 2 },
    });
  return child;
};
