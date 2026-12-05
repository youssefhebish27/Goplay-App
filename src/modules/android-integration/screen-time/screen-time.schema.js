// Description: Validation rules for lock now.

import { z } from "zod";

export const lockSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
  body: z.object({ minutes: z.union([z.literal(30), z.literal(60), z.null()]) }),
});

export const childIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});
