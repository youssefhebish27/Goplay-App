import "dotenv/config";
import { app } from "./app.js";
import { startDiscovery } from "./lib/discovery.js";
import { prisma } from "./lib/prisma.js";

const port = process.env.PORT || 5000;
const server = app.listen(port, (err) => {
  if (err) {
    // Express 5 passes listen errors here (for example, the port is already in use).
    console.error(
      err.code === "EADDRINUSE"
        ? `Port ${port} is already in use. Stop the other server (or set PORT in .env) and try again.`
        : err
    );
    process.exit(1);
  }
  console.log(`GoPlay API running on http://localhost:${port}`);
  startDiscovery(port); // the phones find this laptop on any Wi-Fi or hotspot
  prisma.$queryRaw`SELECT 1`.catch(() => {}); // opens the first database connection now, not inside the first request
});

// -> Keep the apps' connections open between requests (Node closes them after 5 s): no new handshake each time
server.keepAliveTimeout = 120_000;
server.headersTimeout = 125_000;