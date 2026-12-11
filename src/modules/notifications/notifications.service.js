import { prisma } from "../../lib/prisma.js";

const KEEP_DELETED_DAYS = 7;

// The bell list (not deleted), or with deleted=true the "Recently deleted" list (the last 7 days).
// Anything deleted more than 7 days ago is removed for good first.
export async function getAllNotifications({ parentId, unreadOnly = false, deleted = false } = {}) {
  await prisma.notification.deleteMany({
    where: { ...(parentId ? { parentId } : {}), deletedAt: { lt: new Date(Date.now() - KEEP_DELETED_DAYS * 86400_000) } },
  });
  return prisma.notification.findMany({
    where: {
      ...(parentId ? { parentId } : {}),
      ...(unreadOnly ? { readAt: null } : {}),
      deletedAt: deleted ? { not: null } : null,
    },
    orderBy: deleted ? { deletedAt: "desc" } : { createdAt: "desc" },
  });
}

// "Mark all as read"
export async function markAllRead(parentId) {
  const r = await prisma.notification.updateMany({ where: { parentId, readAt: null, deletedAt: null }, data: { readAt: new Date() } });
  return { count: r.count };
}

// Swipe to delete → "Recently deleted" (restore within 7 days)
export async function softDeleteNotification(id) {
  return prisma.notification.update({ where: { id }, data: { deletedAt: new Date(), readAt: new Date() } });
}

export async function restoreNotification(id) {
  return prisma.notification.update({ where: { id }, data: { deletedAt: null } });
}

// "Empty" in Recently deleted: removes them for good now
export async function emptyDeleted(parentId) {
  const r = await prisma.notification.deleteMany({ where: { parentId, deletedAt: { not: null } } });
  return { count: r.count };
}

export async function getNotificationById(id) {
  return prisma.notification.findUnique({
    where: { id },
  });
}

export async function createNotification(data) {
  return prisma.notification.create({
    data: {
      parentId: data.parentId,
      type: data.type,
      data: data.data ?? {},
      readAt: data.readAt ? new Date(data.readAt) : null,
    },
  });
}

export async function updateNotificationById(id, data) {
  return prisma.notification.update({
    where: { id },
    data: {
      ...(data.type !== undefined ? { type: data.type } : {}),
      ...(data.data !== undefined ? { data: data.data } : {}),
      ...(data.readAt !== undefined
        ? { readAt: data.readAt ? new Date(data.readAt) : null }
        : {}),
    },
  });
}

export async function markNotificationRead(id) {
  return prisma.notification.update({
    where: { id },
    data: { readAt: new Date() },
  });
}

export async function deleteNotificationById(id) {
  return prisma.notification.delete({
    where: { id },
  });
}