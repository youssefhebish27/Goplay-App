// Description: The child's phone, seen from the parent app.

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { idSchema, protectionSchema } from "./devices.schema.js";
import * as ctrl from "./devices.controller.js";

export const devicesRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/devices:
 *   get:
 *     summary: The child's connected phone (P-11 polls every 3 s)
 *     tags: [Devices]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       200: { description: "{ data: [Device] } — empty until the phone connects" }
 */
devicesRoutes.get("/children/:id/devices", auth("parent"), validate(idSchema), ctrl.list);

/**
 * @swagger
 * /api/v1/devices/{id}:
 *   delete:
 *     summary: Unpair a phone (P-30)
 *     tags: [Devices]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       204: { description: Unpaired }
 *       404: { description: DEVICE_NOT_FOUND }
 */
devicesRoutes.delete("/devices/:id", auth("parent"), validate(idSchema), ctrl.remove);

/**
 * @swagger
 * /api/v1/child/protection:
 *   post:
 *     summary: The child phone reports its permissions (C-02)
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               accessibility: { type: boolean }
 *               usage: { type: boolean }
 *               overlay: { type: boolean }
 *               battery: { type: boolean }
 *               notifications: { type: boolean }
 *               admin: { type: boolean }
 *     responses:
 *       200: { description: "{ data: { protectionOk, missing } }" }
 */
devicesRoutes.post("/child/protection", auth("device"), validate(protectionSchema), ctrl.protection);
