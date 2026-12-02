// Description: Connects the /register URL to the controller and Swagger docs.
// It provides detailed API documentation for the Flutter developer.

import { Router } from "express";
import { register, login } from "./auth.controller.js";
import { validate } from "../../middleware/validate.js";
import { registerSchema, loginSchema } from "./auth.schema.js";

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

// Description: Connects the /login URL to the controller and Swagger docs.

/**
 * @swagger
 * /api/v1/auth/login:
 *   post:
 *     summary: Login to parent account
 *     description: Authenticates a parent using email and password, returns a JWT token.
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password]
 *             properties:
 *               email:
 *                 type: string
 *                 example: "youssef@example.com"
 *               password:
 *                 type: string
 *                 example: "StrongPass123"
 *     responses:
 *       200:
 *         description: Login successful. Returns user data and token.
 *       400:
 *         description: Validation failed.
 *       401:
 *         description: Unauthorized - Incorrect password.
 *       404:
 *         description: Not Found - Account does not exist.
 *       500:
 *         description: Internal server error.
 */
// -> Validate the login data, then execute the login controller
authRoutes.post("/login", validate(loginSchema), login);