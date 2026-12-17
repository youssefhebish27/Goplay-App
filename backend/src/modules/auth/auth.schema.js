// Description: Validation rules for creating a new parent account.
// It forces a strong password (letters and numbers) and valid email.

import { z } from "zod";
import { EGYPT_PHONE } from "../parents/parents.schema.js";

export const registerSchema = z.object({
  body: z.object({
    // -> Name must be between 2 and 40 characters
    name: z.string().min(2, "Name is too short").max(40, "Name is too long"),
    
    // -> Must be a valid email format
    email: z.string().email("Invalid email format"),
    
    // -> Password must be at least 8 chars and contain both letters and numbers
    password: z.string()
      .min(8, "Password must be at least 8 characters")
      .max(72, "Password is too long")
      .regex(/^(?=.*[a-zA-Z])(?=.*\d)/, "Password must contain at least one letter and one number"),

    // -> Optional: saved with the new account, so the app needs one request only
    phone: z.string().trim().regex(EGYPT_PHONE, "Use an Egyptian mobile number like 01012345678").optional(),
    language: z.enum(["EN", "AR"]).optional(),
  }),
});
// Description: Validation rules for logging in.
// Checks if the mobile app sends a valid email and a password.

export const loginSchema = z.object({
  body: z.object({
    // -> Must be a valid email format
    email: z.string().email("Invalid email format"),
    
    // -> Password is required (at least 8 characters)
    password: z.string().min(8, "Password must be at least 8 characters"),
  }),
});

// Description: Validation rules for Google Authentication.
// We expect the mobile app to send email, name, and a unique googleId.

export const googleAuthSchema = z.object({
  body: z.object({
    // -> The ID token the app gets from Google Sign-In. The server checks it with Google.
    idToken: z.string().min(20, "Send the Google ID token"),
  }),
});

// Description: P-03 Forgot password — only a valid email.
export const forgotPasswordSchema = z.object({
  body: z.object({
    email: z.string().trim().email("Enter a valid email, like name@mail.com"),
  }),
});

// Description: P-05 — the token from the email link (+ the new password when saving).
const resetToken = z.string().min(20, "Bad link").max(200, "Bad link");
const newPassword = z
  .string()
  .min(8, "Use 8+ characters with a letter and a number")
  .max(72, "Too long")
  .regex(/^(?=.*[a-zA-Z])(?=.*\d)/, "Use 8+ characters with a letter and a number");

export const resetCheckSchema = z.object({ body: z.object({ token: resetToken }) });
export const resetPasswordSchema = z.object({ body: z.object({ token: resetToken, newPassword }) });
