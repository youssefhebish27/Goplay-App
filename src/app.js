import { fileURLToPath } from "node:url";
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
import { rulesRoutes } from "./modules/android-integration/rules/rules.routes.js";
import { schedulesRoutes } from "./modules/android-integration/schedules/schedules.routes.js";
import { parentsRouter } from "./modules/parents/parents.routes.js";
import { categoriesRouter } from "./modules/categories/categories.routes.js";
import { rewardsRouter } from "./modules/rewards/rewards.routes.js";
import { notificationsRouter } from "./modules/notifications/notifications.routes.js";
import { pushTokensRouter } from "./modules/push-tokens/push-tokens.routes.js";

export const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(globalLimiter);

app.get("/", (_req, res) => res.redirect("/docs")); // http://localhost:5000 opens the API docs
// The email logo (reset email): mail apps load it from here once the server is online
app.use("/email", express.static(fileURLToPath(new URL("./assets/email", import.meta.url)), { maxAge: "7d" }));
app.use("/docs", swaggerUi.serve, swaggerUi.setup(swaggerSpec));
app.use("/api/v1/auth", authRoutes);
app.use("/api/v1/parents", parentsRouter);
app.use("/api/v1/children", childrenRoutes);
app.use("/api/v1", pairingRoutes, devicesRoutes, screenTimeRoutes, rulesRoutes, schedulesRoutes); // children/:id/…, child/…, devices/:id
app.use("/api/v1/categories", categoriesRouter);
app.use("/api/v1/rewards", rewardsRouter);
app.use("/api/v1/notifications", notificationsRouter);
app.use("/api/v1/push-tokens", pushTokensRouter);

/**
 * @swagger
 * /api/v1/health:
 *   get:
 *     summary: Is the server up?
 *     description: "Also checks the database. The apps use it to find the server on the Wi-Fi."
 *     tags: [Health]
 *     responses:
 *       200: { description: "{ data: { status: ok, db: connected } }" }
 */
app.get("/api/v1/health", async (_req, res) => {
  await prisma.$queryRaw`SELECT 1`;
  res.json({ data: { status: "ok", db: "connected", port: env.PORT } });
});

app.use(errorHandler);