// Description: The one database client for the whole server.
// DB_DRIVER=neon-ws → Neon's driver over a WebSocket on port 443 (https). Used on Hugging Face Spaces,
// which blocks the normal database port (5432). Anywhere else: the normal Postgres driver (pg).

import { PrismaClient } from "../../generated/prisma/client.ts";
import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaNeon } from "@prisma/adapter-neon";
import { neonConfig } from "@neondatabase/serverless";
import ws from "ws";

const overWebSocket = process.env.DB_DRIVER === "neon-ws";
if (overWebSocket) neonConfig.webSocketConstructor = ws; // Node has no built-in WebSocket client for this driver

const adapter = overWebSocket
  ? new PrismaNeon({ connectionString: process.env.DATABASE_URL })
  : new PrismaPg({ connectionString: process.env.DATABASE_URL });

export const prisma = new PrismaClient({ adapter });
