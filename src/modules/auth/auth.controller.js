// Description: Handles the Register HTTP request and response.
// It calls the service layer and returns specific HTTP status codes.

import * as authService from "./auth.service.js";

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
        message: "This email is already registered. Please log in." 
      });
    }
    
    // -> Step 4: Pass any other unexpected errors to the global error handler
    next(error); 
  }
};

// Description: Handles the Login HTTP request.
// Returns the token if successful, or specific error codes (404, 401).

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
    // -> Step 3: Return 404 Not Found if account does not exist
    if (error.message === "USER_NOT_FOUND") {
      return res.status(404).json({ 
        status: "error", 
        message: "Account not found. Please register first." 
      });
    }
    
    // -> Step 4: Return 401 Unauthorized if password is wrong
    if (error.message === "INVALID_CREDENTIALS") {
      return res.status(401).json({ 
        status: "error", 
        message: "Incorrect email or password." 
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
    // -> Pass the email to the service layer to get a new token
    const result = await authService.generateRefreshToken(req.body);
    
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