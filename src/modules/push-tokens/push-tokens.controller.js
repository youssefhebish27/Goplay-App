import { upsertPushTokenSchema } from "./push-tokens.schema.js";
import {
  deletePushTokenByToken,
  listPushTokens,
  upsertPushToken,
} from "./push-tokens.service.js";

export async function getPushTokens(req, res, next) {
  try {
    const parentId = req.query.parentId ? String(req.query.parentId) : undefined;
    const tokens = await listPushTokens(parentId);
    return res.status(200).json({ data: tokens });
  } catch (err) {
    return next(err);
  }
}

export async function registerPushToken(req, res, next) {
  try {
    const parsed = upsertPushTokenSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        error: {
          code: "VALIDATION_ERROR",
          message: "Invalid push token payload",
          details: parsed.error.flatten(),
        },
      });
    }

    const record = await upsertPushToken(parsed.data);
    return res.status(201).json({ data: record });
  } catch (err) {
    return next(err);
  }
}

export async function removePushToken(req, res, next) {
  try {
    const token = decodeURIComponent(req.params.token);
    await deletePushTokenByToken(token);
    return res.status(204).send();
  } catch (err) {
    if (err?.code === "P2025") {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Push token not found" },
      });
    }
    return next(err);
  }
}