// Description: Children URLs (parent only).

import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import { validate } from "../../middleware/validate.js";
import { createChildSchema, childIdSchema } from "./children.schema.js";
import * as ctrl from "./children.controller.js";

export const childrenRoutes = Router();

/**
 * @swagger
 * /api/v1/children:
 *   get:
 *     summary: The parent's children
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ data: [Child] }" }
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
 *               ageGroup: { type: string, example: "A8_9" }
 *               character: { type: string, example: "k1_boy_yellow" }
 *     responses:
 *       201: { description: "{ data: Child }" }
 *       400: { description: Validation failed }
 */
childrenRoutes.get("/", auth("parent"), ctrl.list);
childrenRoutes.post("/", auth("parent"), validate(createChildSchema), ctrl.create);

/**
 * @swagger
 * /api/v1/children/{id}:
 *   get:
 *     summary: One child
 *     tags: [Children]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, schema: { type: string } }]
 *     responses:
 *       200: { description: "{ data: Child }" }
 *       404: { description: CHILD_NOT_FOUND }
 */
childrenRoutes.get("/:id", auth("parent"), validate(childIdSchema), ctrl.getOne);
