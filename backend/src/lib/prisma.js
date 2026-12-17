// Description: The one database client for the whole server (PostgreSQL on Neon, through the pg driver).

import { PrismaClient } from "../../generated/prisma/client.ts";
import { PrismaPg } from "@prisma/adapter-pg";

// -> Connections stay open for 5 minutes between requests. (pg closes them after 10 s by itself, and opening a new
//    secure one for the next request costs more than the query.)
const adapter = new PrismaPg({
  connectionString: process.env.DATABASE_URL,
  max: 10,
  idleTimeoutMillis: 5 * 60_000,
  keepAlive: true,
});

export const prisma = new PrismaClient({ adapter });
