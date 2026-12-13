// Description: Validation rules for the devices endpoints.

import { z } from "zod";

// -> The child picks their own hero on their phone
export const characterSchema = z.object({
  body: z.object({ character: z.string().regex(/^k[1-6]_[a-z_]+$/, "Unknown character") }),
});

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

// -> The parent types the Parent PIN on the child's phone (before Reset, and later before leaving setup)
export const childPinSchema = z.object({
  body: z.object({ pin: z.string().regex(/^\d{4}$/, "The PIN is 4 digits") }),
});
