import swaggerJSDoc from "swagger-jsdoc";

const options = {
  definition: {
    openapi: "3.0.0",
    info: {
      title: "GoPlay API",
      version: "1.0.0",
      description: "Term 1 API Documentation",
    },
    servers: [{ url: "http://localhost:5000", description: "Development server" }],
    components: { securitySchemes: { bearerAuth: { type: "http", scheme: "bearer", bearerFormat: "JWT" } } },
  },
  apis: ["./src/app.js", "./src/modules/**/*.js"],
};

export const swaggerSpec = swaggerJSDoc(options);