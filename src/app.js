import express from "express";
import cors from "cors";
import helmet from "helmet";
import swaggerUi from "swagger-ui-express";
import { prisma } from "./lib/prisma.js";
import { errorHandler } from "./middleware/error.js";
import { globalLimiter } from "./middleware/rateLimit.js";
import { swaggerSpec } from "./config/swagger.js";
import { env } from "./config/env.js";
import { authRoutes } from "./modules/auth/auth.routes.js";
import { childrenRoutes } from "./modules/children/children.routes.js";
import { pairingRoutes } from "./modules/android-integration/pairing/pairing.routes.js";
import { devicesRoutes } from "./modules/android-integration/devices/devices.routes.js";
import { screenTimeRoutes } from "./modules/android-integration/screen-time/screen-time.routes.js";

export const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(globalLimiter);

app.use("/docs", swaggerUi.serve, swaggerUi.setup(swaggerSpec));
app.use("/api/v1/auth", authRoutes);
app.use("/api/v1/children", childrenRoutes);
app.use("/api/v1", pairingRoutes, devicesRoutes, screenTimeRoutes); // children/:id/…, child/…, devices/:id

app.get("/api/v1/health", async (_req, res) => {
  await prisma.$queryRaw`SELECT 1`;
  res.json({ data: { status: "ok", db: "connected", port: env.PORT } });
});

app.use(errorHandler);