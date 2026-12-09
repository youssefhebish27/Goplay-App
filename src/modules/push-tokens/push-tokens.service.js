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

// -> Only the parent who owns the token can remove it
export async function deletePushTokenByToken(token, parentId) {
  const { count } = await prisma.pushToken.deleteMany({ where: { token, parentId } });
  if (count === 0) {
    const err = new Error("Push token not found");
    err.code = "P2025";
    throw err;
  }
}