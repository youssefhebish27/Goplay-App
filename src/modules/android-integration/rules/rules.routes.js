// Description: The child's screen rules (parent only).

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { rulesSchema, childIdSchema } from "./rules.schema.js";
import * as ctrl from "./rules.controller.js";

export const rulesRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/rules:
 *   get:
 *     summary: The child's daily limits
 *     tags: [Rules]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200:
 *         description: "The limits."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Rules' }
 *       404:
 *         description: "CHILD_NOT_FOUND - no child with this id for this parent"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *   put:
 *     summary: Save the child's daily limits
 *     description: "From 30 to 480 minutes, in steps of 15. For the same limit every day, send the same number twice. The child's phone gets the new limits on its next check."
 *     tags: [Rules]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [schoolDayLimitMin, weekendLimitMin]
 *             properties:
 *               schoolDayLimitMin: { type: integer, example: 180 }
 *               weekendLimitMin: { type: integer, example: 240 }
 *     responses:
 *       200:
 *         description: "Saved."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Rules' }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       404:
 *         description: "CHILD_NOT_FOUND - no child with this id for this parent"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
rulesRoutes.get("/children/:id/rules", auth("parent"), validate(childIdSchema), ctrl.get);
rulesRoutes.put("/children/:id/rules", auth("parent"), validate(rulesSchema), ctrl.save);
