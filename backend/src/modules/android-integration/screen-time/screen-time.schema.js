// Description: Validation rules for lock now.

import { z } from "zod";

export const lockSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
  body: z.object({ minutes: z.union([z.literal(30), z.literal(60), z.null()]) }),
});

// -> P-16b Add time: 15, 30 or 60 more minutes for today
export const bonusSchema = z.object({
  params: z.object({ id: z.string().uuid() }),
  body: z.object({ minutes: z.union([z.literal(15), z.literal(30), z.literal(60)]) }),
});

// -> Open during Bedtime: 15, 30 or 60 minutes, or null = until the schedule ends
export const openSchema = z.object({
  params: z.object({ id: z.string().uuid() }),
  body: z.object({ minutes: z.union([z.literal(15), z.literal(30), z.literal(60), z.null()]) }),
});

export const childIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});

const DATE = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Bad date");
const app = z.object({ pkg: z.string().min(1).max(200), name: z.string().min(1).max(100), min: z.number().int().min(0).max(1440) });

// -> The phone's minutes used on one Cairo day (it sends today, and yesterday once after midnight),
//    and the apps those minutes went to (the same count, so they add up to usedMin)
export const usageSchema = z.object({
  body: z.object({
    date: DATE,
    usedMin: z.number().int().min(0).max(1440),
    inUse: z.boolean().optional(), // the screen is on and a counted app is in front right now
    apps: z.array(app).max(10).optional(),
  }),
});

// POST /child/usage-report: Android's own usage records for the last days (the phone sends it every few minutes)
export const usageReportSchema = z.object({
  body: z.object({
    days: z.array(z.object({ date: DATE, usedMin: z.number().int().min(0).max(1440), apps: z.array(app).max(10) })).max(10),
    icons: z
      .array(z.object({ pkg: z.string().min(1).max(200), name: z.string().min(1).max(100), icon: z.string().max(60_000).nullable() }))
      .max(30)
      .optional(),
  }),
});
