// Description: Handles the Register HTTP request and response.
// It calls the service layer and returns specific HTTP status codes.

import * as authService from "./auth.service.js";
import { resetLinkPage } from "./emails/resetLinkPage.js";

export const register = async (req, res, next) => {
  try {
    // -> Step 1: Pass the validated body data to the service layer
    const parent = await authService.registerParent(req.body);
    
    // -> Step 2: Return 201 Created on successful registration
    res.status(201).json({
      status: "success",
      message: "Parent account created successfully",
      data: parent,
    });
  } catch (error) {
    // -> Step 3: Return 409 Conflict if email is already registered
    if (error.message === "EMAIL_EXISTS") {
      return res.status(409).json({ 
        status: "error", 
        message: "This email is already registered. Please log in.",
        error: { code: "EMAIL_EXISTS", message: "This email already has an account." },
      });
    }
    
    // -> Step 4: Pass any other unexpected errors to the global error handler
    next(error); 
  }
};

// Description: Handles the Login HTTP request.
// Returns the token if successful, or 401 for a wrong email or password (one answer for both).

export const login = async (req, res, next) => {
  try {
    // -> Step 1: Pass login data to the service layer
    const result = await authService.loginParent(req.body);
    
    // -> Step 2: Return 200 OK on successful login
    res.status(200).json({
      status: "success",
      message: "Login successful",
      data: result,
    });
  } catch (error) {
    // -> Step 4: Return 401 Unauthorized if password is wrong
    if (error.message === "INVALID_CREDENTIALS") {
      return res.status(401).json({
        status: "error",
        message: "Incorrect email or password.",
        error: { code: "INVALID_CREDENTIALS", message: "Email or password is wrong." },
      });
    }
    
    // -> Step 5: Pass other unexpected errors to the global error handler
    next(error); 
  }
};

// Description: Handles the Google Auth HTTP request.
// Calls the service layer and returns a 200 OK status with the token.

export const googleAuth = async (req, res, next) => {
  try {
    // -> Step 1: Pass the Google data to the service layer
    const result = await authService.googleAuthParent(req.body);
    
    // -> Step 2: Return success response with user data and token
    res.status(200).json({
      status: "success",
      message: "Google Authentication successful",
      data: result,
    });
  } catch (error) {
    // -> Step 3: Pass any unexpected errors to the global error handler
    next(error); 
  }
};

// Description: Handles the Refresh Token HTTP request.

export const refreshToken = async (req, res, next) => {
  try {
    // -> The current token already proved who this is (auth middleware)
    const result = await authService.generateRefreshToken(req.user.sub);
    
    // -> Return a 200 OK response with the fresh token
    res.status(200).json({
      status: "success",
      message: "Token refreshed successfully",
      data: result,
    });
  } catch (error) {
    // -> Handle the case where the user requesting the token no longer exists
    if (error.message === "USER_NOT_FOUND") {
      return res.status(404).json({ 
        status: "error", 
        message: "Account not found." 
      });
    }
    
    next(error);
  }
};

// Description: P-03 Forgot password. 202 when the email was sent; 404 EMAIL_NOT_FOUND when no account has this email.
// The email link points back to this server: PUBLIC_URL in .env, or the address the phone used.
export const forgotPassword = async (req, res) => {
  const base = process.env.PUBLIC_URL || `${req.protocol}://${req.get("host")}`;
  await authService.forgotPassword(req.body, base);
  res.status(202).json({ data: { sent: true } });
};

// Description: P-05 opens: is the link still good? (old or used → 400 RESET_LINK_INVALID → P-05x)
export const resetCheck = async (req, res) => {
  res.json({ data: await authService.checkResetToken(req.body) });
};

// Description: P-05 Save password.
export const resetPassword = async (req, res) => {
  res.json({ data: await authService.resetPassword(req.body) });
};

// Description: The page behind the email button: opens GoPlay on P-05 (see emails/resetLinkPage.js).
export const resetLink = async (req, res) => {
  const state = await authService.resetLinkState(req.query.token);
  res
    .set("Content-Security-Policy", "default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'")
    .set("Cache-Control", "no-store")
    .type("html")
    .send(resetLinkPage(req.query.token, state));
};
