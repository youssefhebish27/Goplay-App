// Description: The child's schedules (parent only): Bedtime, School and others.

import { Router } from "express";
import { auth } from "../../../middleware/auth.js";
import { validate } from "../../../middleware/validate.js";
import { createScheduleSchema, updateScheduleSchema, scheduleIdSchema, childIdSchema } from "./schedules.schema.js";
import * as ctrl from "./schedules.controller.js";

export const schedulesRoutes = Router();

/**
 * @swagger
 * /api/v1/children/{id}/schedules:
 *   get:
 *     summary: The child's schedules
 *     description: "Bedtime, School and any other quiet times, earliest start first."
 *     tags: [Schedules]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     responses:
 *       200: { description: "[{ id, name, icon, days, start, end, enabled }]" }
 *   post:
 *     summary: Add a schedule
 *     description: "The phone is locked between start and end on the chosen days (Cairo time). End can be after midnight (21:00–07:00). Up to 6 schedules. The child's phone gets it on its next sync."
 *     tags: [Schedules]
 *     security: [{ bearerAuth: [] }]
 *     parameters: [{ in: path, name: id, required: true, description: The child's id, schema: { type: string } }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [name, days, start, end]
 *             properties:
 *               name: { type: string, example: Bedtime }
 *               icon: { type: string, example: "🌙" }
 *               days: { type: array, items: { type: string, enum: [SUN, MON, TUE, WED, THU, FRI, SAT] } }
 *               start: { type: string, example: "21:00" }
 *               end: { type: string, example: "07:00" }
 *               enabled: { type: boolean, example: true }
 *     responses:
 *       201: { description: "The new schedule" }
 *       400: { description: "VALIDATION_ERROR" }
 *       409: { description: "TOO_MANY_SCHEDULES" }
 */
schedulesRoutes.get("/children/:id/schedules", auth("parent"), validate(childIdSchema), ctrl.list);
schedulesRoutes.post("/children/:id/schedules", auth("parent"), validate(createScheduleSchema), ctrl.create);

/**
 * @swagger
 * /api/v1/children/{id}/schedules/{scheduleId}:
 *   patch:
 *     summary: Change a schedule (or turn it on / off)
 *     tags: [Schedules]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - { in: path, name: id, required: true, description: The child's id, schema: { type: string } }
 *       - { in: path, name: scheduleId, required: true, schema: { type: string } }
 *     responses:
 *       200: { description: "The changed schedule" }
 *       404: { description: "SCHEDULE_NOT_FOUND" }
 *   delete:
 *     summary: Remove a schedule
 *     tags: [Schedules]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - { in: path, name: id, required: true, description: The child's id, schema: { type: string } }
 *       - { in: path, name: scheduleId, required: true, schema: { type: string } }
 *     responses:
 *       204: { description: "Removed" }
 */
schedulesRoutes.patch("/children/:id/schedules/:scheduleId", auth("parent"), validate(updateScheduleSchema), ctrl.update);
schedulesRoutes.delete("/children/:id/schedules/:scheduleId", auth("parent"), validate(scheduleIdSchema), ctrl.remove);
