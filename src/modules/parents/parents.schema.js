// Description: Validation rules for the parent's own account.

import { z } from "zod";

// -> Egyptian mobile: 11 digits, starts with 010, 011, 012 or 015
export const EGYPT_PHONE = /^01[0125]\d{8}$/;

const notificationPrefsSchema = z
  .object({
    reviews: z.boolean().optional(),
    rewards: z.boolean().optional(),
    locks: z.boolean().optional(),
    dailySummary: z.boolean().optional(),
  })
  .strict();

const parentIdParams = z.object({ id: z.string().uuid("Invalid parent ID format") });
const pin = z.string().regex(/^\d{4}$/, "The PIN is 4 digits");

// The same rule as sign up
const newPassword = z
  .string()
  .min(8, "Password must be at least 8 characters")
  .max(72, "Password is too long")
  .regex(/^(?=.*[a-zA-Z])(?=.*\d)/, "Password must contain at least one letter and one number");

export const parentIdParamSchema = z.object({ params: parentIdParams });

export const updateParentSchema = z.object({
  params: parentIdParams,
  body: z
    .object({
      name: z.string().trim().min(2, "Name must be at least 2 characters").max(100).optional(),
      phone: z.string().trim().regex(EGYPT_PHONE, "Use an Egyptian mobile number like 01012345678").optional(),
      language: z.enum(["EN", "AR"]).optional(),
      kidsCallMe: z.string().trim().min(1, "Too short").max(20, "Too long").optional(),
      notificationPrefs: notificationPrefsSchema.optional(),
    })
    .refine((b) => Object.keys(b).length > 0, "Send at least one field"),
});

export const updatePinSchema = z.object({
  params: parentIdParams,
  body: z.object({
    pin,
    currentPin: pin.optional(), // needed only when a PIN already exists
  }),
});

// -> Forgot PIN: the new PIN + the account password, or a Google ID token for a Google account
// The account password, or a Google ID token for an account with no password: exactly one of the two
const proof = { password: z.string().min(1).max(72).optional(), googleIdToken: z.string().min(20).optional() };
const oneProof = (b) => (b.password === undefined) !== (b.googleIdToken === undefined);

export const resetPinSchema = z.object({
  params: parentIdParams,
  body: z.object({ pin, ...proof }).refine(oneProof, "Send password or googleIdToken"),
});

// -> A Google account adds a password (to log in with the email too, and for Forgot PIN / Delete account)
export const setPasswordSchema = z.object({
  params: parentIdParams,
  body: z.object({ newPassword, googleIdToken: z.string().min(20) }),
});

// -> Delete the account: the password (or Google) again
export const deleteParentSchema = z.object({
  params: parentIdParams,
  body: z.object(proof).refine(oneProof, "Send password or googleIdToken"),
});

export const verifyPinSchema = z.object({
  params: parentIdParams,
  body: z.object({ pin }),
});

// -> P-27 Change password: the current one, then a new strong one (same rules as sign up)
export const changePasswordSchema = z.object({
  params: parentIdParams,
  body: z
    .object({
      currentPassword: z.string().min(1, "Type your current password"),
      newPassword,
    })
    .refine((b) => b.currentPassword !== b.newPassword, { message: "The new password is the same as the old one", path: ["newPassword"] }),
});
