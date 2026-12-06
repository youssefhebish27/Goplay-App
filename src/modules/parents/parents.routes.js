import { Router } from "express";
import {
  createParentHandler,
  listParentsHandler,
  getParentHandler,
  updateParentHandler,
  updatePinHandler,
  deleteParentHandler,
} from "./parents.controller.js";

export const parentsRouter = Router();

/**
 * @swagger
 * tags:
 *   name: Parents
 *   description: Parent profile, preferences, and PIN management
 */

/**
 * @swagger
 * /api/v1/parents:
 *   post:
 *     summary: Create a new parent profile
 *     tags: [Parents]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, email]
 *             properties:
 *               name:
 *                 type: string
 *                 example: Ahmed Hassan
 *               email:
 *                 type: string
 *                 example: ahmed@example.com
 *               phone:
 *                 type: string
 *                 example: "+201001234567"
 *               language:
 *                 type: string
 *                 enum: [EN, AR]
 *                 default: AR
 *               kidsCallMe:
 *                 type: string
 *                 example: بابا
 *               notificationPrefs:
 *                 type: object
 *                 properties:
 *                   reviews:
 *                     type: boolean
 *                   rewards:
 *                     type: boolean
 *                   locks:
 *                     type: boolean
 *                   dailySummary:
 *                     type: boolean
 *     responses:
 *       201:
 *         description: Parent created successfully
 *       400:
 *         description: Validation error
 *       409:
 *         description: Email already exists
 *   get:
 *     summary: Get all parents
 *     tags: [Parents]
 *     responses:
 *       200:
 *         description: List of parents
 */
parentsRouter.post("/", createParentHandler);
parentsRouter.get("/", listParentsHandler);

/**
 * @swagger
 * /api/v1/parents/{id}:
 *   get:
 *     summary: Get parent profile by ID
 *     tags: [Parents]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     responses:
 *       200:
 *         description: Parent details with children
 *       404:
 *         description: Parent not found
 *   patch:
 *     summary: Update parent profile and preferences
 *     tags: [Parents]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               name:
 *                 type: string
 *               phone:
 *                 type: string
 *               language:
 *                 type: string
 *                 enum: [EN, AR]
 *               kidsCallMe:
 *                 type: string
 *               notificationPrefs:
 *                 type: object
 *     responses:
 *       200:
 *         description: Parent updated
 *       404:
 *         description: Parent not found
 *   delete:
 *     summary: Delete parent account
 *     tags: [Parents]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     responses:
 *       200:
 *         description: Parent deleted
 *       404:
 *         description: Parent not found
 */
parentsRouter.get("/:id", getParentHandler);
parentsRouter.patch("/:id", updateParentHandler);
parentsRouter.delete("/:id", deleteParentHandler);

/**
 * @swagger
 * /api/v1/parents/{id}/pin:
 *   patch:
 *     summary: Set or update parent PIN code
 *     tags: [Parents]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [pin]
 *             properties:
 *               pin:
 *                 type: string
 *                 example: "1234"
 *     responses:
 *       200:
 *         description: PIN updated successfully
 *       400:
 *         description: Invalid PIN format
 *       404:
 *         description: Parent not found
 */
parentsRouter.patch("/:id/pin", updatePinHandler);