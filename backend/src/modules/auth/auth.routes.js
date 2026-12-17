// Description: Connects the /register URL to the controller and Swagger docs.
// It provides detailed API documentation for the Flutter developer.

import { Router } from "express";
import { register, login, googleAuth, refreshToken, forgotPassword, resetCheck, resetPassword, resetLink } from "./auth.controller.js";
import { loginLimiter, forgotLimiter } from "../../middleware/rateLimit.js";
import { validate } from "../../middleware/validate.js";
import { auth } from "../../middleware/auth.js";
import {
  registerSchema,
  loginSchema,
  googleAuthSchema,
  forgotPasswordSchema,
  resetCheckSchema,
  resetPasswordSchema,
} from "./auth.schema.js";

export const authRoutes = Router();

/**
 * @swagger
 * /api/v1/auth/register:
 *   post:
 *     summary: Create a parent account
 *     description: "The password needs 8+ characters with a letter and a number. The answer has the token, so the parent is logged in right away."
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, email, password]
 *             properties:
 *               name: { type: string, example: "Youssef Hebish" }
 *               email: { type: string, example: "youssef@example.com" }
 *               password: { type: string, example: "StrongPass123" }
 *               phone: { type: string, example: "01012345678", description: "Optional" }
 *               language: { type: string, enum: [EN, AR], description: "Optional" }
 *     responses:
 *       201: { description: "Account created. Returns the user and the token." }
 *       400:
 *         description: "VALIDATION_ERROR - for example a weak password or a wrong email"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       409:
 *         description: "EMAIL_EXISTS or PHONE_EXISTS - already used by another account"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
// -> First validate the incoming data with Zod, then execute the register controller
authRoutes.post("/register", validate(registerSchema), register);

// Description: Connects the /login URL to the controller and Swagger docs.

/**
 * @swagger
 * /api/v1/auth/login:
 *   post:
 *     summary: Log in with email and password
 *     description: "Returns the token to use with Authorize. The same error is given for a wrong email or a wrong password, so nobody can guess which emails exist."
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password]
 *             properties:
 *               email: { type: string, example: "youssef@example.com" }
 *               password: { type: string, example: "StrongPass123" }
 *     responses:
 *       200: { description: "Logged in. Returns the user and the token." }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       401:
 *         description: "INVALID_CREDENTIALS - wrong email or password"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       429:
 *         description: "TOO_MANY_ATTEMPTS - 10 wrong tries in 15 minutes for this email. retryAfterSec says how long to wait."
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
// -> Validate the login data, then execute the login controller
authRoutes.post("/login", validate(loginSchema), loginLimiter, login);

// Description: Connects the /google-auth URL to the controller and Swagger.

/**
 * @swagger
 * /api/v1/auth/google-auth:
 *   post:
 *     summary: Log in with Google
 *     description: "The app signs in with Google and sends the ID token it gets. The server checks it with Google and takes the email and name from Google, so nobody can log in by just typing an email. Makes a new account the first time; an existing account with the same email gets linked to Google. Needs GOOGLE_CLIENT_ID in the server's .env."
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [idToken]
 *             properties:
 *               idToken: { type: string, example: "eyJhbGciOiJSUzI1NiIs...", description: "From Google Sign-In on the phone" }
 *     responses:
 *       200: { description: "Logged in. Returns the user and the token." }
 *       400:
 *         description: "VALIDATION_ERROR - idToken is missing"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       401:
 *         description: "GOOGLE_TOKEN_INVALID - Google says no, it is old, or it was made for another app"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       502: { description: "GOOGLE_UNREACHABLE - the server could not reach Google" }
 *       503: { description: "GOOGLE_NOT_SET - GOOGLE_CLIENT_ID is missing in the server's .env" }
 */
// -> Validate the Google data, then execute the controller
authRoutes.post("/google-auth", validate(googleAuthSchema), googleAuth);

// Description: Connects the /refresh-token URL to the controller and Swagger.

/**
 * @swagger
 * /api/v1/auth/refresh-token:
 *   post:
 *     summary: Get a new token
 *     description: "Send your current token (Authorize). You get a new one that works for 7 more days, so the parent does not have to log in again. A token from before a password change is refused."
 *     tags: [Auth]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ data: { token } } - the new token." }
 *       401:
 *         description: "No token, an old token, or TOKEN_REVOKED - the password was changed, log in again"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
// -> The current token proves who this is; no body needed
authRoutes.post("/refresh-token", auth("parent"), refreshToken);

/**
 * @swagger
 * /api/v1/auth/forgot-password:
 *   post:
 *     summary: Send a password reset email
 *     description: "Always answers 202, even if the email has no account, so nobody can guess which emails exist. The link in the email works for 15 minutes and only once. A new link cancels the old one."
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email]
 *             properties:
 *               email: { type: string, example: "youssef@example.com" }
 *     responses:
 *       202:
 *         description: "The email is on its way (if the account exists)."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { sent: { type: boolean, example: true } } }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       429:
 *         description: "TOO_MANY_REQUESTS - 3 emails per hour for one address"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
authRoutes.post("/forgot-password", validate(forgotPasswordSchema), forgotLimiter, forgotPassword);

/**
 * @swagger
 * /api/v1/auth/reset-check:
 *   post:
 *     summary: Check a reset link before showing the new password page
 *     description: "The app calls this when the parent opens the link from the email."
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [token]
 *             properties:
 *               token: { type: string, description: "The token from the email link" }
 *     responses:
 *       200:
 *         description: "The link is good."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { ok: { type: boolean, example: true }, email: { type: string, example: 'youssef@example.com' } } }
 *       400:
 *         description: "RESET_LINK_INVALID - the link is old, already used or wrong"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
authRoutes.post("/reset-check", validate(resetCheckSchema), resetCheck);

/**
 * @swagger
 * /api/v1/auth/reset-password:
 *   post:
 *     summary: Save the new password
 *     description: "Uses up the link, so it cannot be used again."
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [token, newPassword]
 *             properties:
 *               token: { type: string, description: "The token from the email link" }
 *               newPassword: { type: string, example: "NewGoplay2027", description: "8+ characters with a letter and a number" }
 *     responses:
 *       200:
 *         description: "Password changed."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { ok: { type: boolean, example: true }, email: { type: string, example: 'youssef@example.com' } } }
 *       400:
 *         description: "RESET_LINK_INVALID, or VALIDATION_ERROR for a weak password"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
authRoutes.post("/reset-password", validate(resetPasswordSchema), resetPassword);

/**
 * @swagger
 * /api/v1/auth/reset-link:
 *   get:
 *     summary: The page the email button opens
 *     description: "A small web page that opens the GoPlay app on the new password page. Open it from the phone, not from here."
 *     tags: [Auth]
 *     parameters:
 *       - { in: query, name: token, required: true, schema: { type: string } }
 *     responses:
 *       200: { description: "An HTML page" }
 */
authRoutes.get("/reset-link", resetLink);
