// Description: Validation for the child's schedules (Bedtime, School, …): name, days, start, end.

import { z } from "zod";

const time = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, "Use HH:mm, like 21:00");
const days = z
  .array(z.enum(["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]))
  .min(1, "Pick at least one day")
  .refine((d) => new Set(d).size === d.length, "A day is there twice");

const body = z
  .object({
    name: z.string().trim().min(1, "Give it a name").max(30, "30 letters at most"),
    icon: z.string().max(8).optional(),
    days,
    start: time,
    end: time,
    enabled: z.boolean().optional(),
  })
  .refine((b) => b.start !== b.end, { message: "Start and end can't be the same", path: ["end"] });

export const createScheduleSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
  body,
});

export const updateScheduleSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id"), scheduleId: z.string().uuid("Bad schedule id") }),
  body: z
    .object({
      name: z.string().trim().min(1).max(30).optional(),
      icon: z.string().max(8).optional(),
      days: days.optional(),
      start: time.optional(),
      end: time.optional(),
      enabled: z.boolean().optional(),
    })
    .refine((b) => !(b.start && b.end && b.start === b.end), { message: "Start and end can't be the same", path: ["end"] }),
});

export const scheduleIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id"), scheduleId: z.string().uuid("Bad schedule id") }),
});

export const childIdSchema = z.object({
  params: z.object({ id: z.string().uuid("Bad child id") }),
});
