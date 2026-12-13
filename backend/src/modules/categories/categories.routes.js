import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import {
  createCategory,
  deleteCategory,
  getCategory,
  listCategories,
  updateCategory,
} from "./categories.controller.js";

export const categoriesRouter = Router();

/**
 * @openapi
 * /api/v1/categories:
 *   get:
 *     summary: Get all categories
 *     tags: [Categories]
 *     responses:
 *       200:
 *         description: List of categories
 *   post:
 *     summary: Create a new category
 *     description: "Admin only. There are no admin accounts yet, so this answers 403 for now; categories come from the database."
 *     security: [{ bearerAuth: [] }]
 *     tags: [Categories]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [key, nameEn, nameAr, emoji, aiChecked]
 *             properties:
 *               key:
 *                 type: string
 *                 example: building
 *               nameEn:
 *                 type: string
 *                 example: Building
 *               nameAr:
 *                 type: string
 *                 example: بناء وتركيب
 *               emoji:
 *                 type: string
 *                 example: "🧱"
 *               aiChecked:
 *                 type: boolean
 *                 example: true
 *     responses:
 *       201:
 *         description: Category created
 */
categoriesRouter.get("/", listCategories);
categoriesRouter.post("/", auth("admin"), createCategory);

/**
 * @openapi
 * /api/v1/categories/{key}:
 *   get:
 *     summary: Get a category by key
 *     tags: [Categories]
 *     parameters:
 *       - in: path
 *         name: key
 *         required: true
 *         schema:
 *           type: string
 *         example: building
 *     responses:
 *       200:
 *         description: Category details
 *       404:
 *         description: Category not found
 *   patch:
 *     summary: Update a category by key
 *     description: "Admin only. There are no admin accounts yet, so this answers 403 for now; categories come from the database."
 *     security: [{ bearerAuth: [] }]
 *     tags: [Categories]
 *     parameters:
 *       - in: path
 *         name: key
 *         required: true
 *         schema:
 *           type: string
 *         example: building
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               nameEn:
 *                 type: string
 *               nameAr:
 *                 type: string
 *               emoji:
 *                 type: string
 *               aiChecked:
 *                 type: boolean
 *     responses:
 *       200:
 *         description: Category updated
 *       404:
 *         description: Category not found
 *   delete:
 *     summary: Delete a category by key
 *     description: "Admin only. There are no admin accounts yet, so this answers 403 for now; categories come from the database."
 *     security: [{ bearerAuth: [] }]
 *     tags: [Categories]
 *     parameters:
 *       - in: path
 *         name: key
 *         required: true
 *         schema:
 *           type: string
 *         example: building
 *     responses:
 *       204:
 *         description: Category deleted
 *       404:
 *         description: Category not found
 */
categoriesRouter.get("/:key", getCategory);
categoriesRouter.patch("/:key", auth("admin"), updateCategory);
categoriesRouter.delete("/:key", auth("admin"), deleteCategory);