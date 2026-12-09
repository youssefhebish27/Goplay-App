import { prisma } from "../../lib/prisma.js";

export async function getAllNotifications({ parentId, unreadOnly = false } = {}) {
  return prisma.notification.findMany({
    where: {
      ...(parentId ? { parentId } : {}),
      ...(unreadOnly ? { readAt: null } : {}),
    },
    orderBy: { createdAt: "desc" },
  });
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