import { AppError } from "../utils/AppError.js";

export function errorHandler(err, req, res, _next) {
  if (err instanceof AppError) {
    return res.status(err.status).json({
      error: { code: err.code, message: err.message, details: err.details },
    });
  }
  console.error(err);
  res.status(500).json({
    error: { code: "SERVER_ERROR", message: "Something went wrong" },
  });
}