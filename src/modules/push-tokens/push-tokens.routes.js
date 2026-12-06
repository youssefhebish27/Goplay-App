import { Router } from "express";
import {
  getPushTokens,
  registerPushToken,
  removePushToken,
} from "./push-tokens.controller.js";

export const pushTokensRouter = Router();

/**
 * @openapi
 * /api/v1/push-tokens:
 *   get:
 *     summary: Get registered push tokens
 *     tags: [PushTokens]
 *     parameters:
 *       - in: query
 *         name: parentId
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: List of push tokens
 *   post:
 *     summary: Register or update a push token for a parent
 *     tags: [PushTokens]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [parentId, token]
 *             properties:
 *               parentId:
 *                 type: string
 *                 example: "550e8400-e29b-41d4-a716-446655440000"
 *               token:
 *                 type: string
 *                 example: "fcm_device_token_example_123"
 *     responses:
 *       201:
 *         description: Push token saved
 */
pushTokensRouter.get("/", getPushTokens);
pushTokensRouter.post("/", registerPushToken);

/**
 * @openapi
 * /api/v1/push-tokens/{token}:
 *   delete:
 *     summary: Delete a push token
 *     tags: [PushTokens]
 *     parameters:
 *       - in: path
 *         name: token
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       204:
 *         description: Push token deleted
 *       404:
 *         description: Push token not found
 */
pushTokensRouter.delete("/:token", removePushToken);