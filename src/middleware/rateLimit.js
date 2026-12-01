import rateLimit from "express-rate-limit";

export const globalLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 100,
  message: { error: { code: "TOO_MANY_REQUESTS", message: "Too many requests, try again later." } },
});

export const authLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 5,
  message: { error: { code: "AUTH_RATE_LIMIT", message: "Too many login attempts, try again in a minute." } },
});