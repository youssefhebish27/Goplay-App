import {
  createNotificationSchema,
  updateNotificationSchema,
} from "./notifications.schema.js";
import {
  createNotification,
  deleteNotificationById,
  emptyDeleted,
  getAllNotifications,
  markAllRead,
  restoreNotification,
  softDeleteNotification,
  getNotificationById,
  markNotificationRead,
  updateNotificationById,
} from "./notifications.service.js";

export async function listNotifications(req, res, next) {
  try {
    const parentId = req.user.sub; // only the logged-in parent's notifications
    const unreadOnly = req.query.unreadOnly === "true";
    const deleted = req.query.deleted === "true"; // "Recently deleted"
    const notifications = await getAllNotifications({ parentId, unreadOnly, deleted });
    return res.status(200).json({ data: notifications });
  } catch (err) {
    return next(err);
  }
}

export async function getNotification(req, res, next) {
  try {
    const notification = await getNotificationById(req.params.id);
    if (!notification || notification.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Notification not found" },
      });
    }
    return res.status(200).json({ data: notification });
  } catch (err) {
    return next(err);
  }
}

export async function addNotification(req, res, next) {
  try {
    const parsed = createNotificationSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        error: {
          code: "VALIDATION_ERROR",
          message: "Invalid notification payload",
          details: parsed.error.flatten(),
        },
      });
    }

    const notification = await createNotification({ ...parsed.data, parentId: req.user.sub });
    return res.status(201).json({ data: notification });
  } catch (err) {
    return next(err);
  }
}

export async function editNotification(req, res, next) {
  try {
    const parsed = updateNotificationSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        error: {
          code: "VALIDATION_ERROR",
          message: "Invalid notification update payload",
          details: parsed.error.flatten(),
        },
      });
    }

    const existing = await getNotificationById(req.params.id);
    if (!existing || existing.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Notification not found" },
      });
    }

    const updated = await updateNotificationById(req.params.id, parsed.data);
    return res.status(200).json({ data: updated });
  } catch (err) {
    return next(err);
  }
}

export async function readNotification(req, res, next) {
  try {
    const existing = await getNotificationById(req.params.id);
    if (!existing || existing.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Notification not found" },
      });
    }

    const updated = await markNotificationRead(req.params.id);
    return res.status(200).json({ data: updated });
  } catch (err) {
    return next(err);
  }
}

export async function removeNotification(req, res, next) {
  try {
    const existing = await getNotificationById(req.params.id);
    if (!existing || existing.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Notification not found" },
      });
    }

    // Swipe → "Recently deleted" (7 days). ?forever=true (from Recently deleted) removes it now.
    if (req.query.forever === "true") await deleteNotificationById(req.params.id);
    else await softDeleteNotification(req.params.id);
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
}

export async function readAllNotifications(req, res, next) {
  try {
    return res.status(200).json({ data: await markAllRead(req.user.sub) });
  } catch (err) {
    return next(err);
  }
}

export async function restoreOne(req, res, next) {
  try {
    const existing = await getNotificationById(req.params.id);
    if (!existing || existing.parentId !== req.user.sub || !existing.deletedAt) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Notification not found" },
      });
    }
    return res.status(200).json({ data: await restoreNotification(req.params.id) });
  } catch (err) {
    return next(err);
  }
}

export async function emptyTrash(req, res, next) {
  try {
    return res.status(200).json({ data: await emptyDeleted(req.user.sub) });
  } catch (err) {
    return next(err);
  }
}
