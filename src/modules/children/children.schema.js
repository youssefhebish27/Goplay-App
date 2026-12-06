import { z } from "zod";

const ageGroupEnum = z.enum(["A6_7", "A8_9", "A10_11", "A12_13"]);

export const createChildSchema = z.object({
  parentId: z.string().uuid("Invalid parent ID format"),
  name: z.string().min(1, "Name is required").max(100),
  ageGroup: ageGroupEnum,
  interests: z.array(z.string().min(1)).optional().default([]),
  character: z.string().min(1).max(50).optional().default("k1_boy_yellow"),
});

export const updateChildSchema = z.object({
  name: z.string().min(1).max(100).optional(),
  ageGroup: ageGroupEnum.optional(),
  interests: z.array(z.string().min(1)).optional(),
  character: z.string().min(1).max(50).optional(),
});

export const childIdParamSchema = z.object({
  id: z.string().uuid("Invalid child ID format"),
});

export const parentChildrenQuerySchema = z.object({
  parentId: z.string().uuid("Invalid parent ID format").optional(),
});