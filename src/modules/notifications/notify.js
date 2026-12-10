// Description: Saves a notification for the child's parent (P-20 bell). Called by the server itself
// when something happens on the child's phone: protection off / back on, phone connected.
// (Push to the parent's phone comes later with Firebase; the bell already shows these.)

import { prisma } from "../../lib/prisma.js";

export const notifyAboutChild = async (childId, type, extra = {}) => {
  try {
    const child = await prisma.child.findUnique({ where: { id: childId }, select: { parentId: true, name: true } });
    if (!child) return;
    await prisma.notification.create({
      data: { parentId: child.parentId, type, data: { childId, childName: child.name, ...extra } },
    });
  } catch (e) {
    console.error("notification not saved", type, e.message); // never break the phone's request for this
  }
};
