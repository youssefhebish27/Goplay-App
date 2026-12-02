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