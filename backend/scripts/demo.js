// npm run demo: checks the laptop, starts the GoPlay server and prints the address the phones need.
import "dotenv/config";
import net from "node:net";
import os from "node:os";

const port = Number(process.env.PORT || 5000);
const line = "=".repeat(62);
const say = (...a) => console.log(...a);

const health = async () => {
  try {
    const res = await fetch(`http://localhost:${port}/api/v1/health`, { signal: AbortSignal.timeout(15000) });
    return res.ok ? "connected" : "NOT connected. The laptop needs internet for the database.";
  } catch {
    return null; // nothing answers yet
  }
};

// 1. Is the port free? If GoPlay is already running in another terminal, just show the addresses.
const free = await new Promise((resolve) => {
  const s = net.createServer().once("error", () => resolve(false)).once("listening", () => s.close(() => resolve(true)));
  s.listen(port);
});
let db;
let already = false;
if (!free) {
  db = await health();
  if (db === null) {
    say(`
✖ Port ${port} is used by another program (not GoPlay). Close it, or set PORT in .env.
`);
    process.exit(1);
  }
  already = true;
} else {
  // 2. Start the server (the same code as npm run start)
  await import("../src/server.js");
  // 3. The database is online (Neon), so the laptop needs internet
  for (let i = 0; i < 20 && !db; i++) {
    db = await health();
    if (!db) await new Promise((r) => setTimeout(r, 500)); // the server is still starting
  }
  db ??= "NOT connected. The laptop needs internet for the database.";
}

// 4. The laptop's addresses on the Wi-Fi / hotspot (virtual network cards left out)
const skip = /vethernet|virtualbox|vmware|wsl|hyper-v|loopback|bluetooth|docker/i;
const addresses = Object.entries(os.networkInterfaces())
  .filter(([name]) => !skip.test(name))
  .flatMap(([name, list]) => list.filter((a) => a.family === "IPv4" && !a.internal).map((a) => ({ name, ip: a.address })));

say(`\n${line}`);
say(already ? "  GoPlay server is already running (in another terminal)" : "  GoPlay server is running");
say(line);
say(`  Database : ${db}`);
if (addresses.length === 0) {
  say("  Network  : none. Connect the laptop to the hotspot / Wi-Fi first.");
} else {
  for (const a of addresses) say(`  Laptop   : ${a.ip}   (${a.name})`);
  say(`  Swagger  : http://${addresses[0].ip}:${port}/docs  (or http://localhost:${port}/docs)`);
}
say(line);
say("  The apps find this server by themselves on the same hotspot.");
say("  If one says \"Can't find the GoPlay server\", type the Laptop address above.");
if (!already) say("  Stop the server: Ctrl + C");
say(`${line}\n`);
