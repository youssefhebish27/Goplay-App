// Description: Children URLs (parent only).

import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import { validate } from "../../middleware/validate.js";
import { createChildSchema, childIdSchema, updateChildSchema } from "./children.schema.js";
import * as ctrl from "./children.controller.js";

export const childrenRoutes = Router();

/**
 * @swagger
 * /api/v1/children:
 *   get:
 *     summary: List the parent's children
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200:
 *         description: "The children."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: array, items: { $ref: '#/components/schemas/Child' } }
 *       401:
 *         description: "No token, or the token is wrong or old. Log in again."
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *   post:
 *     summary: Add a child
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, ageGroup]
 *             properties:
 *               name: { type: string, example: "Adam" }
 *               ageGroup: { type: string, enum: [A6_7, A8_9, A10_11, A12_13], example: "A8_9" }
 *               character: { type: string, example: "k1_boy_yellow", description: "The picture the child picked" }
 *     responses:
 *       201:
 *         description: "The new child."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Child' }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
childrenRoutes.get("/", auth("parent"), ctrl.list);
childrenRoutes.post("/", auth("parent"), validate(createChildSchema), ctrl.create);

/**
 * @swagger
 * /api/v1/children/{id}:
 *   get:
 *     summary: Get one child
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200:
 *         description: "The child."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Child' }
 *       404:
 *         description: "CHILD_NOT_FOUND - no child with this id for this parent"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
childrenRoutes.get("/:id", auth("parent"), validate(childIdSchema), ctrl.getOne);

/**
 * @swagger
 * /api/v1/children/{id}:
 *   patch:
 *     summary: Edit a child
 *     description: "Send only the fields you want to change."
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               name: { type: string, example: "Adam" }
 *               ageGroup: { type: string, enum: [A6_7, A8_9, A10_11, A12_13], example: "A8_9" }
 *               character: { type: string, example: "k1_boy_yellow" }
 *               interests: { type: array, items: { type: string }, example: ["building", "drawing"] }
 *               kidsCallMe: { type: string, example: "Dad", description: "Optional, with the first setup: what the kids call the parent" }
 *               rules: { type: object, description: "Optional, with the first setup: the daily limits", properties: { schoolDayLimitMin: { type: integer, example: 180 }, weekendLimitMin: { type: integer, example: 240 } } }
 *     responses:
 *       200:
 *         description: "The child after the change."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Child' }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       404:
 *         description: "CHILD_NOT_FOUND - no child with this id for this parent"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
childrenRoutes.patch("/:id", auth("parent"), validate(updateChildSchema), ctrl.update);

/**
 * @swagger
 * /api/v1/children/{id}:
 *   delete:
 *     summary: Delete a child
 *     description: "Deletes the child with their rules and history. If the child has a connected phone, it is disconnected. Cannot be undone."
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200: { description: "{ data: { deleted: true } }" }
 *       404: { description: "CHILD_NOT_FOUND - no child with this id for this parent" }
 */
childrenRoutes.delete("/:id", auth("parent"), validate(childIdSchema), ctrl.remove);
