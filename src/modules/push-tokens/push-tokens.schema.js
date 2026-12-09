import { z } from "zod";

export const upsertPushTokenSchema = z.object({
  token: z.string().trim().min(1),
});