import { z } from "zod";

export const createNotificationSchema = z.object({
  parentId: z.string().uuid(),
  type: z.string().trim().min(1),
  data: z.record(z.any()).default({}),
  readAt: z.string().datetime().optional().nullable(),
});

export const updateNotificationSchema = z.object({
  type: z.string().trim().min(1).optional(),
  data: z.record(z.any()).optional(),
  readAt: z.string().datetime().optional().nullable(),
});