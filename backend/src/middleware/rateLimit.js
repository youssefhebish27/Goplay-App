import rateLimit, { ipKeyGenerator } from "express-rate-limit";

// -> Who is asking. Online, every request reaches us through Render's proxy, so req.ip is the proxy's address and
//    all the families would share one counter. Cloudflare (in front of Render) writes the phone's real address in
//    cf-connecting-ip and always overwrites what a client sends. On the laptop there is no proxy: req.ip is right.
const phoneIp = (req) => ipKeyGenerator((process.env.RENDER && req.headers["cf-connecting-ip"]) || req.ip);

// -> 2000 / 5 min for one address: a home or a classroom shares one Wi-Fi address, and one child phone makes
//    about 50 calls in 5 minutes
export const globalLimiter = rateLimit({
  windowMs: 5 * 60 * 1000,
  max: 2000,
  keyGenerator: phoneIp,
  message: { error: { code: "TOO_MANY_REQUESTS", message: "Too many requests, try again later." } },
});

export const authLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 5,
  keyGenerator: phoneIp,
  message: { error: { code: "AUTH_RATE_LIMIT", message: "Too many login attempts, try again in a minute." } },
});

// -> POST /child/connect: 10 wrong codes / 15 min per IP (a right code is not counted)
export const connectLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  keyGenerator: phoneIp,
  skipSuccessfulRequests: true,
  message: { error: { code: "TOO_MANY_REQUESTS", message: "Too many tries. Wait a few minutes.", details: { retryAfterSec: 900 } } },
});

// -> Answer 429 with how long to wait, so the app can show a countdown
const tooMany = (code, message) => (req, res) =>
  res.status(429).json({
    error: {
      code,
      message,
      details: { retryAfterSec: Math.max(1, Math.ceil((req.rateLimit.resetTime - Date.now()) / 1000)) },
    },
  });
const byEmail = (req) => String(req.body?.email ?? "").trim().toLowerCase();

// -> P-01z: 10 wrong logins in 15 minutes for one email → wait (a right password is not counted)
export const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  skipSuccessfulRequests: true,
  keyGenerator: byEmail,
  handler: tooMany("TOO_MANY_ATTEMPTS", "Too many tries. Wait a little or reset your password."),
});

// -> P-03x: 3 reset emails per hour for one email address
export const forgotLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 3,
  keyGenerator: byEmail,
  handler: tooMany("TOO_MANY_REQUESTS", "Too many requests. Try again later."),
});
