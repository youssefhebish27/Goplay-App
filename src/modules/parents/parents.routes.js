// Description: The parent's own account (parent token only).

import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import { validate } from "../../middleware/validate.js";
import { updateMeSchema, pinSchema, verifyPinSchema } from "./parents.schema.js";
import * as ctrl from "./parents.controller.js";

export const parentsRoutes = Router();

/**
 * @swagger
 * /api/v1/me:
 *   get:
 *     summary: The logged-in parent
 *     description: "Also says where the first setup stopped (setup.step), so the app opens the right page: PIN → CHILD → RULES → CONNECT → DONE."
 *     tags: [Me]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200:
 *         description: "The parent."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Me' }
 *       401:
 *         description: "No token, or the token is wrong or old. Log in again."
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *   patch:
 *     summary: Change the phone number, what the kids call the parent, or the language
 *     description: "Send only the fields you want to change."
 *     tags: [Me]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               phone: { type: string, example: "01012345678", description: "Egyptian mobile: 11 digits starting with 010, 011, 012 or 015" }
 *               kidsCallMe: { type: string, example: "Dad" }
 *               language: { type: string, enum: [AR, EN] }
 *     responses:
 *       200:
 *         description: "The parent after the change."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Me' }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       409:
 *         description: "PHONE_EXISTS - another account has this phone number"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
parentsRoutes.get("/", auth("parent"), ctrl.getMe);
parentsRoutes.patch("/", auth("parent"), validate(updateMeSchema), ctrl.updateMe);

/**
 * @swagger
 * /api/v1/me/pin:
 *   put:
 *     summary: Create or change the 4-digit Parent PIN
 *     description: "The PIN protects the parent's pages from the child. To change an old PIN, also send currentPin. Easy PINs like 1111 or 1234 are refused."
 *     tags: [Me]
 *     security: [{ bearerAuth: [] }]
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
 *       200:
 *         description: "Saved. hasPin is now true."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { $ref: '#/components/schemas/Me' }
 *       400:
 *         description: "VALIDATION_ERROR, or WEAK_PIN for an easy PIN"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       403:
 *         description: "WRONG_PIN - currentPin is wrong"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       409:
 *         description: "PIN_EXISTS - a PIN is already set, send currentPin to change it"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
parentsRoutes.put("/pin", auth("parent"), validate(pinSchema), ctrl.setPin);


/**
 * @swagger
 * /api/v1/me/pin/verify:
 *   post:
 *     summary: Check the Parent PIN
 *     description: "Used to leave Child Mode. After 3 wrong PINs, wait 1 minute."
 *     tags: [Me]
 *     security: [{ bearerAuth: [] }]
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
 *       200:
 *         description: "Right PIN."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { ok: { type: boolean, example: true } } }
 *       401:
 *         description: "PIN_WRONG - triesLeft says how many tries are left"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       409:
 *         description: "PIN_NOT_SET - create a PIN first"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       429:
 *         description: "PIN_LOCKED - 3 wrong PINs, wait retryAfterSec (60) seconds"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
parentsRoutes.post("/pin/verify", auth("parent"), validate(verifyPinSchema), ctrl.verifyPin);
