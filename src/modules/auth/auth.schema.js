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