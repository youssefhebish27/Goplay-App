// Description: The logged-in parent's own account. Every route needs the parent token, and :id must be that parent
// (the id comes back from log in / create account as data.user.id).

import { Router } from "express";
import { auth, ownParent } from "../../middleware/auth.js";
import { validate } from "../../middleware/validate.js";
import { parentIdParamSchema, updateParentSchema, updatePinSchema, verifyPinSchema, resetPinSchema, changePasswordSchema, deleteParentSchema, setPasswordSchema } from "./parents.schema.js";
import {
  getParentHandler,
  updateParentHandler,
  updatePinHandler,
  verifyPinHandler,
  resetPinHandler,
  deleteParentHandler,
  changePasswordHandler,
  setPasswordHandler,
} from "./parents.controller.js";

export const parentsRouter = Router();

const me = [auth("parent"), ownParent];

/**
 * @swagger
 * /api/v1/parents/{id}:
 *   get:
 *     summary: The logged-in parent
 *     description: "Also says where the first setup stopped (setup.step), so the app opens the right page: PIN → CHILD → RULES → CONNECT → DONE. :id must be your own id."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id (data.user.id from log in), schema: { type: string } }]
 *     responses:
 *       200:
 *         description: "The parent."
 *         content: { application/json: { schema: { type: object, properties: { data: { $ref: '#/components/schemas/Parent' } } } } }
 *       401: { description: "No token, or the token is wrong or old." }
 *       403: { description: "FORBIDDEN - this is not your id" }
 *   patch:
 *     summary: Change the name, phone, language, what the kids call the parent, or the notification settings
 *     description: "Send only the fields you want to change."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               name: { type: string, example: "Ahmed Hassan" }
 *               phone: { type: string, example: "01012345678", description: "Egyptian mobile: 11 digits starting with 010, 011, 012 or 015" }
 *               language: { type: string, enum: [AR, EN] }
 *               kidsCallMe: { type: string, example: "Dad" }
 *               notificationPrefs:
 *                 type: object
 *                 properties:
 *                   reviews: { type: boolean, example: true }
 *                   rewards: { type: boolean, example: true }
 *                   locks: { type: boolean, example: true }
 *                   dailySummary: { type: boolean, example: false }
 *     responses:
 *       200: { description: "The parent after the change." }
 *       400: { description: "VALIDATION_ERROR" }
 *       403: { description: "FORBIDDEN - this is not your id" }
 *       409: { description: "PHONE_EXISTS - another account has this phone number" }
 *   delete:
 *     summary: Delete the account
 *     description: "Deletes the parent with their children, the children's phones, rewards and notifications. Cannot be undone. Needs the account password, or googleIdToken for an account that logs in with Google only."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               password: { type: string, example: "MyPass@2026" }
 *               googleIdToken: { type: string, description: "Instead of password, for a Google-only account" }
 *     responses:
 *       200: { description: "{ data: { deleted: true } }" }
 *       400: { description: "VALIDATION_ERROR - send password or googleIdToken" }
 *       401: { description: "WRONG_PASSWORD" }
 *       403: { description: "GOOGLE_MISMATCH, or FORBIDDEN - this is not your id" }
 *       409: { description: "NO_PASSWORD - this account logs in with Google: send googleIdToken" }
 */
parentsRouter.get("/:id", ...me, validate(parentIdParamSchema), getParentHandler);
parentsRouter.patch("/:id", ...me, validate(updateParentSchema), updateParentHandler);
parentsRouter.delete("/:id", ...me, validate(deleteParentSchema), deleteParentHandler);

/**
 * @swagger
 * /api/v1/parents/{id}/pin:
 *   patch:
 *     summary: Create or change the 4-digit Parent PIN
 *     description: "The PIN protects the parent's pages from the child. To change an old PIN, also send currentPin. Easy PINs like 1111 or 1234 are refused."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [pin]
 *             properties:
 *               pin: { type: string, example: "4826" }
 *               currentPin: { type: string, example: "1357", description: "Only when changing an old PIN" }
 *     responses:
 *       200: { description: "Saved. hasPin is now true." }
 *       400: { description: "VALIDATION_ERROR, or WEAK_PIN for an easy PIN" }
 *       403: { description: "WRONG_PIN - currentPin is wrong (or FORBIDDEN - not your id)" }
 *       409: { description: "PIN_EXISTS - a PIN is already set, send currentPin to change it" }
 */
parentsRouter.patch("/:id/pin", ...me, validate(updatePinSchema), updatePinHandler);

/**
 * @swagger
 * /api/v1/parents/{id}/pin/verify:
 *   post:
 *     summary: Check the Parent PIN
 *     description: "Used to leave Child Mode. After 3 wrong PINs, wait 1 minute."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [pin]
 *             properties:
 *               pin: { type: string, example: "4826" }
 *     responses:
 *       200: { description: "{ data: { ok: true } }" }
 *       401: { description: "PIN_WRONG - triesLeft says how many tries are left" }
 *       409: { description: "PIN_NOT_SET - create a PIN first" }
 *       429: { description: "PIN_LOCKED - 3 wrong PINs, wait retryAfterSec (60) seconds" }
 */
parentsRouter.post("/:id/pin/verify", ...me, validate(verifyPinSchema), verifyPinHandler);

/**
 * @swagger
 * /api/v1/parents/{id}/pin/reset:
 *   post:
 *     summary: Forgot PIN - set a new PIN with the account password (or Google)
 *     description: "Send the new pin with the account password, or with googleIdToken for an account that logs in with Google. Clears the wrong-PIN wait."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [pin]
 *             properties:
 *               pin: { type: string, example: "4826" }
 *               password: { type: string, example: "Secret123" }
 *               googleIdToken: { type: string, description: "Instead of password, for a Google account" }
 *     responses:
 *       200: { description: "The parent (hasPin true)" }
 *       400: { description: "WEAK_PIN" }
 *       401: { description: "WRONG_PASSWORD" }
 *       403: { description: "GOOGLE_MISMATCH - a different Google account" }
 *       409: { description: "NO_PASSWORD - this account logs in with Google" }
 */
parentsRouter.post("/:id/pin/reset", ...me, validate(resetPinSchema), resetPinHandler);

/**
 * @swagger
 * /api/v1/parents/{id}/password:
 *   patch:
 *     summary: Change the password
 *     description: "The current password, then the new one. Every other phone is logged out (TOKEN_REVOKED); this phone gets a new token in the answer."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [currentPassword, newPassword]
 *             properties:
 *               currentPassword: { type: string }
 *               newPassword: { type: string, example: "newPass123" }
 *     responses:
 *       200: { description: "{ data: { ok: true, token } }: keep the new token" }
 *       400: { description: "VALIDATION_ERROR (weak, or the same as the old one)" }
 *       403: { description: "WRONG_PASSWORD" }
 *       409: { description: "NO_PASSWORD - a Google-only account" }
 */
parentsRouter.patch("/:id/password", ...me, validate(changePasswordSchema), changePasswordHandler);

/**
 * @swagger
 * /api/v1/parents/{id}/password:
 *   post:
 *     summary: Add a password (an account made with Google)
 *     description: "Confirm with the same Google account (googleIdToken), then the new password (same rules as sign up). Every other phone is logged out; this phone gets a new token in the answer."
 *     tags: [Parents]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: Your parent id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [newPassword, googleIdToken]
 *             properties:
 *               newPassword: { type: string, example: "newPass123" }
 *               googleIdToken: { type: string }
 *     responses:
 *       200: { description: "{ data: { ok: true, token } }: keep the new token" }
 *       400: { description: "VALIDATION_ERROR (weak password)" }
 *       401: { description: "GOOGLE_TOKEN_INVALID" }
 *       403: { description: "GOOGLE_MISMATCH - a different Google account" }
 *       409: { description: "HAS_PASSWORD - change it instead (PATCH)" }
 */
parentsRouter.post("/:id/password", ...me, validate(setPasswordSchema), setPasswordHandler);
