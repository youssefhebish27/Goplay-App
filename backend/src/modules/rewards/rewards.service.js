import { prisma } from "../../lib/prisma.js";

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