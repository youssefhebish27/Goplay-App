import { z } from "zod";

export const createRewardSchema = z.object({
  title: z.string().trim().min(1),
  emoji: z.string().trim().min(1).optional().nullable(),
  imagePath: z.string().trim().min(1).optional().nullable(),
  points: z.coerce.number().int().positive(),
  hidden: z.boolean().optional(),
});

// -> P-09: the whole Reward Shop in one request (with an id = change it, without = new)
export const saveRewardsSchema = z.object({
  save: z
    .array(z.object({ id: z.string().uuid().optional(), title: z.string().trim().min(1), emoji: z.string().trim().min(1).nullish(), points: z.coerce.number().int().positive() }))
    .max(50),
  remove: z.array(z.string().uuid()).max(50).default([]),
});

export const updateRewardSchema = z.object({
  title: z.string().trim().min(1).optional(),
  emoji: z.string().trim().min(1).optional().nullable(),
  imagePath: z.string().trim().min(1).optional().nullable(),
  points: z.coerce.number().int().positive().optional(),
  hidden: z.boolean().optional(),
});