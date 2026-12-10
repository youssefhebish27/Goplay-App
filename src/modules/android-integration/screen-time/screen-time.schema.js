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

export const childIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});

// -> The phone's minutes used on one Cairo day (it sends today, and yesterday once after midnight)
export const usageSchema = z.object({
  body: z.object({
    date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Bad date"),
    usedMin: z.number().int().min(0).max(1440),
  }),
});
