import { Router } from "express";
import {
  createChildHandler,
  listChildrenHandler,
  getChildHandler,
  updateChildHandler,
  deleteChildHandler,
} from "./children.controller.js";

export const childrenRouter = Router();

/**
 * @swagger
 * tags:
 *   name: Children
 *   description: Child profiles, age groups, interests, and character management
 */

/**
 * @swagger
 * /api/v1/children:
 *   post:
 *     summary: Create a new child profile
 *     tags: [Children]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [parentId, name, ageGroup]
 *             properties:
 *               parentId:
 *                 type: string
 *                 format: uuid
 *                 example: "550e8400-e29b-41d4-a716-446655440000"
 *               name:
 *                 type: string
 *                 example: Omar
 *               ageGroup:
 *                 type: string
 *                 enum: [A6_7, A8_9, A10_11, A12_13]
 *                 example: A8_9
 *               interests:
 *                 type: array
 *                 items:
 *                   type: string
 *                 example: ["building", "drawing"]
 *               character:
 *                 type: string
 *                 example: "k1_boy_yellow"
 *     responses:
 *       201:
 *         description: Child created successfully
 *       400:
 *         description: Validation error
 *       404:
 *         description: Parent not found
 *   get:
 *     summary: Get children (optionally filtered by parentId)
 *     tags: [Children]
 *     parameters:
 *       - in: query
 *         name: parentId
 *         required: false
 *         schema:
 *           type: string
 *           format: uuid
 *     responses:
 *       200:
 *         description: List of children
 */
childrenRouter.post("/", createChildHandler);
childrenRouter.get("/", listChildrenHandler);

/**
 * @swagger
 * /api/v1/children/{id}:
 *   get:
 *     summary: Get child profile by ID
 *     tags: [Children]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     responses:
 *       200:
 *         description: Child details
 *       404:
 *         description: Child not found
 *   patch:
 *     summary: Update child profile
 *     tags: [Children]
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
 *               ageGroup:
 *                 type: string
 *                 enum: [A6_7, A8_9, A10_11, A12_13]
 *               interests:
 *                 type: array
 *                 items:
 *                   type: string
 *               character:
 *                 type: string
 *     responses:
 *       200:
 *         description: Child updated
 *       404:
 *         description: Child not found
 *   delete:
 *     summary: Delete child profile
 *     tags: [Children]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     responses:
 *       200:
 *         description: Child deleted
 *       404:
 *         description: Child not found
 */
childrenRouter.get("/:id", getChildHandler);
childrenRouter.patch("/:id", updateChildHandler);
childrenRouter.delete("/:id", deleteChildHandler);