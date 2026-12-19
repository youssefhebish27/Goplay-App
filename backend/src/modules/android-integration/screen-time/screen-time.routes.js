// Description: Lock now / unlock and screen time (parent), and the policy sync (child phone).

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { lockSchema, openSchema, childIdSchema, bonusSchema, usageSchema, usageReportSchema } from "./screen-time.schema.js";
import * as ctrl from "./screen-time.controller.js";

export const screenTimeRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/lock:
 *   post:
 *     summary: Lock the child's phone now
 *     description: "The phone locks within a few seconds. delivered turns true when the phone has locked."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               minutes: { type: integer, nullable: true, example: 60, description: "30 or 60, or null to lock until the parent unlocks" }
 *     responses:
 *       201:
 *         description: "Locked."
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data: { type: object, properties: { lockedUntil: { type: string, format: date-time, nullable: true }, delivered: { type: boolean, example: false } } }
 *       400:
 *         description: "VALIDATION_ERROR"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *       409:
 *         description: "NO_DEVICE - the child has no connected phone. ALREADY_LOCKED - a schedule (Bedtime …) keeps the phone locked now"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 *   delete:
 *     summary: Unlock the child's phone
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200: { description: "Unlocked. The answer is the new screen time (as GET /children/{id}/screen-time)." }
 *       409:
 *         description: "NOT_LOCKED - the phone is not locked"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
screenTimeRoutes.post("/children/:id/lock", auth("parent"), validate(lockSchema), ctrl.lock);
screenTimeRoutes.delete("/children/:id/lock", auth("parent"), validate(childIdSchema), ctrl.unlock);

/**
 * @swagger
 * /api/v1/children/{id}/open:
 *   post:
 *     summary: Open the child's phone during Bedtime
 *     description: "While a schedule (Bedtime, School…) keeps the phone locked, the parent can open it for some minutes or until the schedule ends. Then the schedule locks it again. POST /children/{id}/lock ends it earlier."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               minutes: { type: integer, nullable: true, example: 60, description: "15, 30 or 60, or null to open until the schedule ends" }
 *     responses:
 *       201: { description: "Open. Same answer as GET /children/{id}/screen-time, with openUntil." }
 *       409:
 *         description: "NO_DEVICE - the child has no connected phone. NOT_LOCKED - no schedule locks the phone now"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
screenTimeRoutes.post("/children/:id/open", auth("parent"), validate(openSchema), ctrl.open);

/**
 * @swagger
 * /api/v1/children/{id}/screen-time:
 *   get:
 *     summary: The child's screen time today
 *     description: "Everything the parent's screen time page needs: minutes used and allowed, locked or not, and the phone."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200: { description: "lockState, lockedUntil, delivered, the minutes and the phone." }
 *       404:
 *         description: "CHILD_NOT_FOUND - no child with this id for this parent"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
screenTimeRoutes.get("/children/:id/screen-time", auth("parent"), validate(childIdSchema), ctrl.screenTime);

/**
 * @swagger
 * /api/v1/child/policy:
 *   get:
 *     summary: The child's phone gets its rules
 *     description: "Called by the child's phone every few seconds with its device token. It gets the limits and any lock, and the server knows the phone is online."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "The rules and the lock state for today." }
 *       401:
 *         description: "DEVICE_REVOKED - the parent disconnected this phone"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
screenTimeRoutes.get("/child/policy", auth("device"), ctrl.policy);

/**
 * @swagger
 * /api/v1/child/rewards:
 *   get:
 *     summary: The child's phone shows the Reward Shop
 *     description: "The rewards the parent set up, cheapest first, and the child's stars. To look at only for now: stars come from missions (Part 2), so nothing can be bought yet."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     responses:
 *       200: { description: "{ stars, rewards: [{ id, title, emoji, points }] }" }
 *       401:
 *         description: "DEVICE_REVOKED - the parent disconnected this phone"
 *         content: { application/json: { schema: { $ref: '#/components/schemas/Error' } } }
 */
screenTimeRoutes.get("/child/rewards", auth("device"), ctrl.rewards);

/**
 * @swagger
 * /api/v1/children/{id}/bonus:
 *   post:
 *     summary: Add time for today
 *     description: "Gives the child 15, 30 or 60 more minutes today only. The child's phone gets it with its next check. Answers with the new screen time."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content: { application/json: { schema: { type: object, required: [minutes], properties: { minutes: { type: integer, enum: [15, 30, 60] } } } } }
 *     responses:
 *       201: { description: "Added. Same answer as GET /children/{id}/screen-time." }
 *       400: { description: "VALIDATION_ERROR - minutes must be 15, 30 or 60" }
 *       404: { description: "CHILD_NOT_FOUND" }
 */
screenTimeRoutes.post("/children/:id/bonus", auth("parent"), validate(bonusSchema), ctrl.addTime);

/**
 * @swagger
 * /api/v1/child/usage:
 *   post:
 *     summary: The phone sends its minutes used
 *     description: "The child's phone counts the minutes the screen was in use and sends them about once a minute. The server keeps the biggest number for that day, so a late report never lowers it. Only today and yesterday (Cairo) are taken."
 *     tags: [Child phone]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [date, usedMin]
 *             properties:
 *               date: { type: string, example: "2026-12-10" }
 *               usedMin: { type: integer, example: 75 }
 *               inUse: { type: boolean, example: true, description: "A counted app is in front right now" }
 *               apps: { type: array, description: "Where those minutes went (top 10, same count)", items: { type: object, properties: { pkg: { type: string, example: "com.google.android.youtube" }, name: { type: string, example: "YouTube" }, min: { type: integer, example: 40 } } } }
 *     responses:
 *       200: { description: "Saved. Answers with the day and its minutes." }
 *       400: { description: "BAD_DATE or VALIDATION_ERROR" }
 */
screenTimeRoutes.post("/child/usage", auth("device"), validate(usageSchema), ctrl.usage);

/**
 * @swagger
 * /api/v1/child/usage-report:
 *   post:
 *     summary: The phone's own usage records (last days + top apps)
 *     description: "Device token. From Android's usage records: minutes per day and the apps used most. Past days fill the 7-day chart; icons are sent once per app."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               days: { type: array, items: { type: object, properties: { date: { type: string }, usedMin: { type: integer }, apps: { type: array, items: { type: object, properties: { pkg: { type: string }, name: { type: string }, min: { type: integer } } } } } } }
 *               icons: { type: array, items: { type: object, properties: { pkg: { type: string }, name: { type: string }, icon: { type: string, description: "PNG, base64" } } } }
 *     responses:
 *       200: { description: "Saved." }
 */
screenTimeRoutes.post("/child/usage-report", auth("device"), validate(usageReportSchema), ctrl.usageReport);

/**
 * @swagger
 * /api/v1/children/{id}/usage:
 *   get:
 *     summary: Screen time for the last 7 days
 *     description: "Minutes used on each of the last 7 days (oldest first) and the average, for the chart on the screen-time page."
 *     tags: [Screen time]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200: { description: "{ days: [{ date, usedMin }], avgMin, topApps: { today: [{ pkg, name, min, icon }], week: [...] } }" }
 */
screenTimeRoutes.get("/children/:id/usage", auth("parent"), validate(childIdSchema), ctrl.usageWeek);
