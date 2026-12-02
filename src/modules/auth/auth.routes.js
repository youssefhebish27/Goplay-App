// Description: Connects the /register URL to the controller and Swagger docs.
// It provides detailed API documentation for the Flutter developer.

import { Router } from "express";
import { register } from "./auth.controller.js";
import { validate } from "../../middleware/validate.js";
import { registerSchema } from "./auth.schema.js";

export const authRoutes = Router();

/**
 * @swagger
 * /api/v1/auth/register:
 *   post:
 *     summary: Create a new parent account
 *     description: Registers a new parent. Fails if the email is already in use or password is weak.
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, email, password]
 *             properties:
 *               name:
 *                 type: string
 *                 example: "Youssef Hebish"
 *               email:
 *                 type: string
 *                 example: "youssef@example.com"
 *               password:
 *                 type: string
 *                 example: "StrongPass123"
 *     responses:
 *       201:
 *         description: Account created successfully.
 *       400:
 *         description: Validation failed (e.g., weak password, invalid email format).
 *       409:
 *         description: Conflict - The email is already registered.
 *       500:
 *         description: Internal server error.
 */
// -> First validate the incoming data with Zod, then execute the register controller
authRoutes.post("/register", validate(registerSchema), register);