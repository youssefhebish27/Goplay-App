// Description: Validation rules for the parent's own account (/me).

import { z } from "zod";

// -> Egyptian mobile: 11 digits, starts with 010, 011, 012 or 015
export const EGYPT_PHONE = /^01[0125]\d{8}$/;

export const updateMeSchema = z.object({
  body: z
    .object({
      phone: z.string().trim().regex(EGYPT_PHONE, "Use an Egyptian mobile number like 01012345678").optional(),
      kidsCallMe: z.string().trim().min(1, "Too short").max(20, "Too long").optional(),
      language: z.enum(["AR", "EN"]).optional(),
    })
    .refine((b) => Object.keys(b).length > 0, "Send at least one field"),
});

export const pinSchema = z.object({
  body: z.object({
    pin: z.string().regex(/^\d{4}$/, "The PIN is 4 digits"),
    currentPin: z.string().regex(/^\d{4}$/).optional(), // needed only when a PIN already exists
  }),
});

export const verifyPinSchema = z.object({
  body: z.object({ pin: z.string().regex(/^\d{4}$/, "The PIN is 4 digits") }),
});
