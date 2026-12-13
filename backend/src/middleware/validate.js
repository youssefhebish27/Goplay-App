// Description: This file checks if the data coming from the user matches our rules (Zod schema).
// If the data is correct, it passes the request to the next step.
// If the data is wrong, it stops the request and returns a 400 error.

export const validate = (schema) => (req, res, next) => {
  try {
    // Check if the request body, query, or params match the schema rules
    schema.parse({
      body: req.body,
      query: req.query,
      params: req.params,
    });
    
    // If valid, go to the next function (the controller)
    next(); 
  } catch (err) {
    // If invalid, return 400 Bad Request with error details
    // (zod 4 puts the problems in err.issues)
    return res.status(400).json({
      status: "error",
      message: "Validation failed",
      errors: err.issues ?? err.errors,
      error: { code: "VALIDATION_ERROR", message: "Validation failed", details: err.issues ?? err.errors },
    });
  }
};