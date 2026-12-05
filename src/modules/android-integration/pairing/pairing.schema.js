// Description: Validation rules for pairing.

import { z } from "zod";

export const codeSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});

export const connectSchema = z.object({
  body: z.object({
    code: z.string().regex(/^\d{6}$/, "The code is 6 digits"),
    model: z.string().trim().min(1).max(80),
    androidVersion: z.string().max(20).optional(),
    fcmToken: z.string().max(4096).nullish(),
  }),
});
