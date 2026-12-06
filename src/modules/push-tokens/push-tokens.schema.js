import { z } from "zod";

export const upsertPushTokenSchema = z.object({
  parentId: z.string().uuid(),
  token: z.string().trim().min(1),
});