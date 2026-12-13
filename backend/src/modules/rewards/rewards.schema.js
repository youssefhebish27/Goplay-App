import { z } from "zod";

export const createRewardSchema = z.object({
  title: z.string().trim().min(1),
  emoji: z.string().trim().min(1).optional().nullable(),
  imagePath: z.string().trim().min(1).optional().nullable(),
  points: z.coerce.number().int().positive(),
  hidden: z.boolean().optional(),
});

export const updateRewardSchema = z.object({
  title: z.string().trim().min(1).optional(),
  emoji: z.string().trim().min(1).optional().nullable(),
  imagePath: z.string().trim().min(1).optional().nullable(),
  points: z.coerce.number().int().positive().optional(),
  hidden: z.boolean().optional(),
});