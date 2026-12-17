import { randomUUID } from "node:crypto";
import { prisma } from "../../lib/prisma.js";

// -> Save the whole Reward Shop together (all or nothing) and answer with the ids, in the order they were sent.
//    parentId is in every where: someone else's reward id changes nothing.
export async function saveRewards(parentId, { save, remove }) {
  const now = Date.now();
  const rows = save.map((r, i) => ({ ...r, isNew: !r.id, id: r.id ?? randomUUID(), createdAt: new Date(now + i) }));
  await prisma.$transaction([
    prisma.reward.deleteMany({ where: { parentId, id: { in: remove } } }),
    ...rows
      .filter((r) => !r.isNew)
      .map((r) => prisma.reward.updateMany({ where: { id: r.id, parentId }, data: { title: r.title, emoji: r.emoji ?? null, points: r.points } })),
    prisma.reward.createMany({
      data: rows
        .filter((r) => r.isNew)
        .map((r) => ({ id: r.id, parentId, title: r.title, emoji: r.emoji ?? null, points: r.points, createdAt: r.createdAt })),
    }),
  ]);
  return rows.map((r) => r.id);
}

export async function getAllRewards({ parentId, includeHidden = false } = {}) {
  return prisma.reward.findMany({
    where: {
      ...(parentId ? { parentId } : {}),
      ...(includeHidden ? {} : { hidden: false }),
    },
    orderBy: { createdAt: "desc" },
  });
}

export async function getRewardById(id) {
  return prisma.reward.findUnique({
    where: { id },
  });
}

export async function createReward(data) {
  return prisma.reward.create({
    data: {
      parentId: data.parentId,
      title: data.title,
      emoji: data.emoji ?? null,
      imagePath: data.imagePath ?? null,
      points: data.points,
      hidden: data.hidden ?? false,
    },
  });
}

export async function updateRewardById(id, data) {
  return prisma.reward.update({
    where: { id },
    data,
  });
}

export async function deleteRewardById(id) {
  return prisma.reward.delete({
    where: { id },
  });
}