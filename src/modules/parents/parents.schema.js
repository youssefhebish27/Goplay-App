import { z } from "zod";

const notificationPrefsSchema = z
  .object({
    reviews: z.boolean().optional(),
    rewards: z.boolean().optional(),
    locks: z.boolean().optional(),
    dailySummary: z.boolean().optional(),
  })
  .strict();

export const createParentSchema = z.object({
  name: z.string().min(2, "Name must be at least 2 characters").max(100),
  email: z.string().email("Invalid email address"),
  phone: z.string().min(8).max(20).optional().nullable(),
  language: z.enum(["EN", "AR"]).optional().default("AR"),
  kidsCallMe: z.string().max(50).optional().nullable(),
  notificationPrefs: notificationPrefsSchema.optional(),
});

export const updateParentSchema = z.object({
  name: z.string().min(2).max(100).optional(),
  phone: z.string().min(8).max(20).optional().nullable(),
  language: z.enum(["EN", "AR"]).optional(),
  kidsCallMe: z.string().max(50).optional().nullable(),
  notificationPrefs: notificationPrefsSchema.optional(),
});

export const updatePinSchema = z.object({
  pin: z
    .string()
    .regex(/^\d{4,6}$/, "PIN must be 4 to 6 digits"),
});

export const parentIdParamSchema = z.object({
  id: z.string().uuid("Invalid parent ID format"),
});