// Description: Validation rules for creating a new parent account.
// It forces a strong password (letters and numbers) and valid email.

import { z } from "zod";

export const registerSchema = z.object({
  body: z.object({
    // -> Name must be between 2 and 40 characters
    name: z.string().min(2, "Name is too short").max(40, "Name is too long"),
    
    // -> Must be a valid email format
    email: z.string().email("Invalid email format"),
    
    // -> Password must be at least 8 chars and contain both letters and numbers
    password: z.string()
      .min(8, "Password must be at least 8 characters")
      .regex(/^(?=.*[a-zA-Z])(?=.*\d)/, "Password must contain at least one letter and one number"),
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
    // -> Must be a valid email format
    email: z.string().email("Invalid email format"),
    
    // -> Name is required to create the account if it doesn't exist
    name: z.string().min(2, "Name is too short"),
    
    // -> Google ID provided by Firebase/Google on the mobile side
    googleId: z.string().min(1, "Google ID is required"),
  }),
});

// Description: Validation rules for refreshing a token.
// The mobile app must send the current, valid email to get a new token.

export const refreshTokenSchema = z.object({
  body: z.object({
    // -> Email is required to identify which user needs a new token
    email: z.string().email("Invalid email format"),
  }),
});