import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import {
  addNotification,
  editNotification,
  emptyTrash,
  readAllNotifications,
  restoreOne,
  getNotification,
  listNotifications,
  readNotification,
  removeNotification,
} from "./notifications.controller.js";

export const notificationsRouter = Router();

// Every route needs the parent token; the parent always comes from the token (never from the body or query).
notificationsRouter.use(auth("parent"));

/**
 * @openapi
 * /api/v1/notifications:
 *   get:
 *     summary: Get all notifications
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: query
 *         name: unreadOnly
 *         schema:
 *           type: boolean
 *     responses:
 *       200:
 *         description: List of notifications
 *   post:
 *     summary: Create a new notification
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [type, data]
 *             properties:
 *               type:
 *                 type: string
 *                 example: "DEVICE_CONNECTED"
 *               data:
 *                 type: object
 *                 example: { "childId": "123", "deviceName": "Galaxy A15" }
 *               readAt:
 *                 type: string
 *                 format: date-time
 *                 nullable: true
 *     responses:
 *       201:
 *         description: Notification created
 */
notificationsRouter.get("/", listNotifications);
notificationsRouter.post("/", addNotification);

/**
 * @openapi
 * /api/v1/notifications/{id}/read:
 *   patch:
 *     summary: Mark a notification as read
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Notification marked as read
 *       404:
 *         description: Notification not found
 */
/**
 * @swagger
 * /api/v1/notifications/read-all:
 *   post:
 *     summary: Mark all as read
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ count }" }
 * /api/v1/notifications/deleted:
 *   delete:
 *     summary: Empty "Recently deleted" (removes them for good)
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ count }" }
 * /api/v1/notifications/{id}/restore:
 *   post:
 *     summary: Bring a deleted notification back (within 7 days)
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       200: { description: "The notification" }
 *       404: { description: "NOT_FOUND" }
 */
notificationsRouter.post("/read-all", readAllNotifications);
notificationsRouter.delete("/deleted", emptyTrash);
notificationsRouter.post("/:id/restore", restoreOne);
notificationsRouter.patch("/:id/read", readNotification);

/**
 * @openapi
 * /api/v1/notifications/{id}:
 *   get:
 *     summary: Get a notification by id
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Notification details
 *       404:
 *         description: Notification not found
 *   patch:
 *     summary: Update a notification by id
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               type:
 *                 type: string
 *               data:
 *                 type: object
 *               readAt:
 *                 type: string
 *                 format: date-time
 *                 nullable: true
 *     responses:
 *       200:
 *         description: Notification updated
 *       404:
 *         description: Notification not found
 *   delete:
 *     summary: Delete a notification by id
 *     tags: [Notifications]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       204:
 *         description: Notification deleted
 *       404:
 *         description: Notification not found
 */
notificationsRouter.get("/:id", getNotification);
notificationsRouter.patch("/:id", editNotification);
notificationsRouter.delete("/:id", removeNotification);