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
 *     summary: Make a 6-digit code to connect the child's phone
 *     description: "The code works for 5 minutes. The parent app shows it as a QR and as digits."
 *     tags: [Pairing]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       201:
 *         description: "The code."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { code: { type: string, example: '482910' }, qr: { type: string, description: 'Text to draw as a QR' }, expiresAt: { type: string, format: date-time } } }
 *       409:
 *         description: "DEVICE_ALREADY_PAIRED - this child already has a phone"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
pairingRoutes.post("/children/:id/pairing-code", auth("parent"), validate(codeSchema), ctrl.createCode);

/**
 * @swagger
 * /api/v1/child/connect:
 *   post:
 *     summary: The child's phone joins with the code
 *     description: "No login needed. The answer has the device token the phone uses from now on, and its rules."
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
 *               fcmToken: { type: string, description: "For notifications (optional)" }
 *     responses:
 *       201: { description: "Connected. Returns deviceToken, deviceId, the child and the rules." }
 *       400:
 *         description: "CODE_INVALID or CODE_EXPIRED"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       409:
 *         description: "DEVICE_ALREADY_PAIRED"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       429:
 *         description: "TOO_MANY_REQUESTS - 10 wrong codes in 15 minutes"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
pairingRoutes.post("/child/connect", connectLimiter, validate(connectSchema), ctrl.connect);
