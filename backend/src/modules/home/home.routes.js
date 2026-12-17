// Description: GET /home: everything the parent's Home screen shows, in one answer
// (the account, every child with the phone and the screen time, and the bell's number).
// Before, the app asked 3 + 2 × children times.

import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import { prisma } from "../../lib/prisma.js";
import { listChildren } from "../children/children.service.js";
import { getParentById } from "../parents/parents.service.js";
import { screenTimeOf } from "../android-integration/screen-time/screen-time.service.js";

export const homeRoutes = Router();

/**
 * @swagger
 * /api/v1/home:
 *   get:
 *     summary: Everything on the parent's Home screen
 *     description: "The account (as GET /parents/{id}), every child with its screen time and phone (as GET /children/{id}/screen-time), and how many notifications are unread."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ data: { me, children: [{ …child, screenTime }], unread } }" }
 */
homeRoutes.get("/home", auth("parent"), async (req, res) => {
  const parentId = req.user.sub;
  const [me, children, unread] = await Promise.all([
    getParentById(parentId),
    listChildren(parentId).then((list) => Promise.all(list.map(async (c) => ({ ...c, screenTime: await screenTimeOf(c) })))),
    prisma.notification.count({ where: { parentId, readAt: null, deletedAt: null } }),
  ]);
  res.json({ data: { me, children, unread } });
});
