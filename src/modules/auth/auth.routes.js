// Description: Connects the /register URL to the controller and Swagger docs.
// It provides detailed API documentation for the Flutter developer.

import { Router } from "express";
import { register, login, googleAuth, refreshToken } from "./auth.controller.js";
import { validate } from "../../middleware/validate.js";
import { registerSchema, loginSchema, googleAuthSchema, refreshTokenSchema } from "./auth.schema.js";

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

// Description: Connects the /google-auth URL to the controller and Swagger.

/**
 * @swagger
 * /api/v1/auth/google-auth:
 *   post:
 *     summary: Authenticate with Google
 *     description: Logs in a parent using Google. Creates a new account if one doesn't exist.
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, name, googleId]
 *             properties:
 *               email:
 *                 type: string
 *                 example: "youssef@gmail.com"
 *               name:
 *                 type: string
 *                 example: "Youssef Google"
 *               googleId:
 *                 type: string
 *                 example: "1029384756googleid"
 *     responses:
 *       200:
 *         description: Authentication successful. Returns user data and token.
 *       400:
 *         description: Validation failed (missing fields).
 *       500:
 *         description: Internal server error.
 */
// -> Validate the Google data, then execute the controller
authRoutes.post("/google-auth", validate(googleAuthSchema), googleAuth);

// Description: Connects the /refresh-token URL to the controller and Swagger.

/**
 * @swagger
 * /api/v1/auth/refresh-token:
 *   post:
 *     summary: Get a new JWT Token
 *     description: Issues a fresh access token for a user without requiring them to log in again.
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email]
 *             properties:
 *               email:
 *                 type: string
 *                 example: "youssef@gmail.com"
 *     responses:
 *       200:
 *         description: Successfully generated a new token.
 *       400:
 *         description: Validation failed (invalid email format).
 *       404:
 *         description: User not found.
 */
// -> Validate the email format, then execute the controller
authRoutes.post("/refresh-token", validate(refreshTokenSchema), refreshToken);