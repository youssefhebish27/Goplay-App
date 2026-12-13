// Description: The child's phone, seen from the parent app.

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { idSchema, protectionSchema, characterSchema, childPinSchema } from "./devices.schema.js";
import * as ctrl from "./devices.controller.js";

export const devicesRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/devices:
 *   get:
 *     summary: The child's connected phone
 *     description: "Empty until the child's phone joins. The parent app asks every 3 seconds while it shows the QR, and moves on when a phone appears."
 *     tags: [Devices]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200:
 *         description: "The phone (or an empty list)."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: array, items: { $ref: '#/components/schemas/Device' } }
 *       404:
 *         description: "CHILD_NOT_FOUND - no child with this id for this parent"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
devicesRoutes.get("/children/:id/devices", auth("parent"), validate(idSchema), ctrl.list);

/**
 * @swagger
 * /api/v1/devices/{id}:
 *   delete:
 *     summary: Disconnect the child's phone
 *     description: "The phone's token stops working right away, and the phone goes back to the start."
 *     tags: [Devices]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The phone's id, schema: { type: string } }]
 *     responses:
 *       204: { description: "Disconnected." }
 *       404:
 *         description: "DEVICE_NOT_FOUND"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
devicesRoutes.delete("/devices/:id", auth("parent"), validate(idSchema), ctrl.remove);

/**
 * @swagger
 * /api/v1/child/protection:
 *   post:
 *     summary: The child's phone says which permissions are on
 *     description: "Called by the child's phone with its device token. If something is off, the parent sees it."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               accessibility: { type: boolean, example: true }
 *               usage: { type: boolean, example: true }
 *               overlay: { type: boolean, example: true }
 *               battery: { type: boolean, example: true }
 *               notifications: { type: boolean, example: true }
 *               admin: { type: boolean, example: true }
 *     responses:
 *       200:
 *         description: "Saved."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { protectionOk: { type: boolean, example: true }, missing: { type: array, items: { type: string }, example: [] } } }
 */
devicesRoutes.post("/child/protection", auth("device"), validate(protectionSchema), ctrl.protection);

/**
 * @swagger
 * /api/v1/child/character:
 *   put:
 *     summary: The child picks their hero
 *     description: "Called by the child's phone the first time the child opens GoPlay. The parent no longer picks the character."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content: { application/json: { schema: { type: object, required: [character], properties: { character: { type: string, example: "k4_girl_pink" } } } } }
 *     responses:
 *       200: { description: "{ data: { id, name, character } }" }
 *       400: { description: "VALIDATION_ERROR - unknown character" }
 *       401: { description: "DEVICE_REVOKED - this phone was disconnected" }
 */
devicesRoutes.put("/child/character", auth("device"), validate(characterSchema), ctrl.character);

/**
 * @swagger
 * /api/v1/child/verify-pin:
 *   post:
 *     summary: Check the Parent PIN on the child's phone
 *     description: "The parent types the Parent PIN on the child's phone (for example before resetting it). Same rules as the parent's own check: 5 wrong tries lock it for a while."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema: { type: object, required: [pin], properties: { pin: { type: string, example: "4826" } } }
 *     responses:
 *       200: { description: "The PIN is right" }
 *       403: { description: "PIN_WRONG (with triesLeft) or PIN_LOCKED" }
 */
devicesRoutes.post("/child/verify-pin", auth("device"), validate(childPinSchema), ctrl.verifyPin);

/**
 * @swagger
 * /api/v1/child/disconnect:
 *   post:
 *     summary: Disconnect this phone from the child's phone
 *     description: "The parent types the Parent PIN on the child's phone. The phone is disconnected (its token stops working) and the parent gets a DEVICE_DISCONNECTED notification at once."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema: { type: object, required: [pin], properties: { pin: { type: string, example: "4826" } } }
 *     responses:
 *       204: { description: "Disconnected." }
 *       403: { description: "PIN_WRONG (with triesLeft) or PIN_LOCKED" }
 */
devicesRoutes.post("/child/disconnect", auth("device"), validate(childPinSchema), ctrl.disconnect);
