// Description: Validation rules for the daily limits (P-08 Screen rules, P-17a Daily limit).

import { z } from "zod";

// -> 30 min to 8 h, in 15-minute steps (the slider on P-08)
const limit = z
  .number()
  .int()
  .min(30, "At least 30 minutes")
  .max(480, "At most 8 hours")
  .refine((m) => m % 15 === 0, "Use 15-minute steps");

export const limitsSchema = z.object({
  schoolDayLimitMin: limit,
  weekendLimitMin: limit, // the app sends the same number when "Different limit on weekends" is off
});

export const rulesSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
  body: limitsSchema,
});

export const childIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});
