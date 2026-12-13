import { z } from "zod";

export const categoryKeyParamSchema = z.object({
  key: z.string().trim().min(1, "Category key is required"),
});

export const createCategorySchema = z.object({
  key: z
    .string()
    .trim()
    .min(1, "Key is required")
    .regex(/^[a-z0-9_-]+$/, "Key must contain lowercase letters, numbers, underscores, or hyphens"),
  nameEn: z.string().trim().min(1, "English name is required"),
  nameAr: z.string().trim().min(1, "Arabic name is required"),
  emoji: z.string().trim().min(1, "Emoji is required"),
  aiChecked: z.boolean(),
});

export const updateCategorySchema = createCategorySchema.omit({ key: true }).partial();