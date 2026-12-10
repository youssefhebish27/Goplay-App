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
