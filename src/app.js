import express from "express";
import cors from "cors";
import helmet from "helmet";
import swaggerUi from "swagger-ui-express";
import { prisma } from "./lib/prisma.js";
import { errorHandler } from "./middleware/error.js";
import { globalLimiter } from "./middleware/rateLimit.js";
import { swaggerSpec } from "./config/swagger.js";
import { env } from "./config/env.js";
import { parentsRouter } from "./modules/parents/parents.routes.js";
import { childrenRouter } from "./modules/children/children.routes.js";
import { categoriesRouter } from "./modules/categories/categories.routes.js";
import { rewardsRouter } from "./modules/rewards/rewards.routes.js";
import { notificationsRouter } from "./modules/notifications/notifications.routes.js";
import { pushTokensRouter } from "./modules/push-tokens/push-tokens.routes.js";

export const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(globalLimiter);

app.use("/docs", swaggerUi.serve, swaggerUi.setup(swaggerSpec));

app.get("/api/v1/health", async (_req, res) => {
  await prisma.$queryRaw`SELECT 1`;
  res.json({ data: { status: "ok", db: "connected", port: env.PORT } });
});

app.use("/api/v1/parents", parentsRouter);
app.use("/api/v1/children", childrenRouter);
app.use("/api/v1/categories", categoriesRouter);
app.use("/api/v1/rewards", rewardsRouter);
app.use("/api/v1/notifications", notificationsRouter);
app.use("/api/v1/push-tokens", pushTokensRouter);

app.use(errorHandler);