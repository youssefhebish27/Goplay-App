// Description: Validation rules for the children endpoints.

import { z } from "zod";

export const createChildSchema = z.object({
  body: z.object({
    name: z.string().trim().min(2, "Name is too short").max(20, "Name is too long"),
    ageGroup: z.enum(["A6_7", "A8_9", "A10_11", "A12_13"]),
    character: z.string().regex(/^k[1-6]_[a-z_]+$/).optional(),
    interests: z.array(z.string()).max(10).optional(),
  }),
});

export const childIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});
