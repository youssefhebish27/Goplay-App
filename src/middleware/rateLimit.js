import rateLimit from "express-rate-limit";

// -> 600 / 5 min: P-11 polls the devices list every 3 s while the QR is shown (≈100 calls in 5 min)
export const globalLimiter = rateLimit({
  windowMs: 5 * 60 * 1000,
  max: 600,
  message: { error: { code: "TOO_MANY_REQUESTS", message: "Too many requests, try again later." } },
});

export const authLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 5,
  message: { error: { code: "AUTH_RATE_LIMIT", message: "Too many login attempts, try again in a minute." } },
});

// -> POST /child/connect: 10 wrong codes / 15 min per IP (a right code is not counted)
export const connectLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  skipSuccessfulRequests: true,
  message: { error: { code: "TOO_MANY_REQUESTS", message: "Too many tries. Wait a few minutes.", details: { retryAfterSec: 900 } } },
});
