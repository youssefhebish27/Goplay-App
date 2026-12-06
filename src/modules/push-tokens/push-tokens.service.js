import { prisma } from "../../lib/prisma.js";

export async function listPushTokens(parentId) {
  return prisma.pushToken.findMany({
    where: parentId ? { parentId } : undefined,
    orderBy: { updatedAt: "desc" },
  });
}

export async function upsertPushToken({ parentId, token }) {
  return prisma.pushToken.upsert({
    where: { token },
    update: { parentId },
    create: { parentId, token },
  });
}

export async function deletePushTokenByToken(token) {
  return prisma.pushToken.delete({
    where: { token },
  });
}