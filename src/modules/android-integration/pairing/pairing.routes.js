// Description: Pairing URLs: the code (parent) and connect (child phone, no login).

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { connectLimiter } from "../../../middleware/rateLimit.js";
import { codeSchema, connectSchema } from "./pairing.schema.js";
import * as ctrl from "./pairing.controller.js";

export const pairingRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/pairing-code:
 *   post:
 *     summary: New 6-digit pairing code, valid 5 minutes (P-11)
 *     tags: [Pairing]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       201: { description: "{ data: { code, qr, expiresAt } }" }
 *       409: { description: DEVICE_ALREADY_PAIRED }
 */
pairingRoutes.post("/children/:id/pairing-code", auth("parent"), validate(codeSchema), ctrl.createCode);

/**
 * @swagger
 * /api/v1/child/connect:
 *   post:
 *     summary: The child phone joins with the code (C-01)
 *     tags: [Pairing]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [code, model]
 *             properties:
 *               code: { type: string, example: "482910" }
 *               model: { type: string, example: "Samsung SM-T585" }
 *               androidVersion: { type: string, example: "8.1.0" }
 *               fcmToken: { type: string }
 *     responses:
 *       201: { description: "{ data: { deviceToken, deviceId, child, policy } }" }
 *       400: { description: CODE_INVALID / CODE_EXPIRED }
 *       409: { description: DEVICE_ALREADY_PAIRED }
 *       429: { description: TOO_MANY_REQUESTS (10 wrong tries / 15 min) }
 */
pairingRoutes.post("/child/connect", connectLimiter, validate(connectSchema), ctrl.connect);
