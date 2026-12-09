import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import {
  getPushTokens,
  registerPushToken,
  removePushToken,
} from "./push-tokens.controller.js";

export const pushTokensRouter = Router();

// Every route needs the parent token; the parent always comes from the token (never from the body or query).
pushTokensRouter.use(auth("parent"));

/**
 * @openapi
 * /api/v1/push-tokens:
 *   get:
 *     summary: Get registered push tokens
 *     tags: [PushTokens]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *     responses:
 *       200:
 *         description: List of push tokens
 *   post:
 *     summary: Register or update a push token for a parent
 *     tags: [PushTokens]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [token]
 *             properties:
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
 *     security: [{ bearerAuth: [] }]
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