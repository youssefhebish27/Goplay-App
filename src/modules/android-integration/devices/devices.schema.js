// Description: Validation rules for the devices endpoints.

import { z } from "zod";

export const idSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad id") }),
});

export const protectionSchema = z.object({
  body: z.object({
    accessibility: z.boolean(),
    usage: z.boolean(),
    overlay: z.boolean(),
    battery: z.boolean(),
    notifications: z.boolean().optional(),
    admin: z.boolean().optional(),
  }),
});
