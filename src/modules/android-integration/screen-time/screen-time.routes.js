// Description: Lock now / unlock and screen time (parent), and the policy sync (child phone).

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { lockSchema, childIdSchema } from "./screen-time.schema.js";
import * as ctrl from "./screen-time.controller.js";

export const screenTimeRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/lock:
 *   post:
 *     summary: Lock the child's phone now (P-16)
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               minutes: { type: integer, nullable: true, example: 60, description: "30, 60 or null = until unlocked" }
 *     responses:
 *       201: { description: "{ data: { lockedUntil, delivered: false } }" }
 *       400: { description: VALIDATION_ERROR }
 *       409: { description: NO_DEVICE }
 *   delete:
 *     summary: Unlock now (P-15b)
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       204: { description: Unlocked }
 *       409: { description: NOT_LOCKED }
 */
screenTimeRoutes.post("/children/:id/lock", auth("parent"), validate(lockSchema), ctrl.lock);
screenTimeRoutes.delete("/children/:id/lock", auth("parent"), validate(childIdSchema), ctrl.unlock);

/**
 * @swagger
 * /api/v1/children/{id}/screen-time:
 *   get:
 *     summary: Everything for the screen-time page (P-15) — lockState, lockedUntil, delivered, device
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       200: { description: "{ data: ScreenTime }" }
 */
screenTimeRoutes.get("/children/:id/screen-time", auth("parent"), validate(childIdSchema), ctrl.screenTime);

/**
 * @swagger
 * /api/v1/child/policy:
 *   get:
 *     summary: The phone's full policy (sync, heartbeat and ack)
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ data: Policy }" }
 *       401: { description: DEVICE_REVOKED }
 */
screenTimeRoutes.get("/child/policy", auth("device"), ctrl.policy);
