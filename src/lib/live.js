// Description: Live updates (Server-Sent Events). Each app keeps one open GET /api/v1/live,
// and the server writes a short line the moment something changes, so nobody waits for the next poll:
//   parent app  ← "changed" {childId}   a child's data changed (lock, rules, hero, usage, protection…)
//               ← "notification" {...}  a new bell notification (the app also shows it as a phone notification)
//   child phone ← "policy"              read /child/policy again now (lock / unlock / rules / unpaired)
//               ← "changed" {childId}   the child's screen should reload (hero changed by the parent…)
// The events carry no private data: the app reads the details again with its own token.
// The polls the apps already do stay as a backup, so a dropped connection only means "a few seconds slower".

import { prisma } from "./prisma.js";

const streams = new Map(); // "parent:<id>" | "device:<id>" → Set of open responses
const UUID = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
const CHILD_URL = new RegExp(`/children/(${UUID})`, "i");
const DEVICE_URL = new RegExp(`/devices/(${UUID})`, "i");
const PARENT_URL = new RegExp(`/parents/(${UUID})$`, "i"); // PATCH /parents/:id (not /pin, /password)

const write = (res, type, data) => {
  try {
    res.write(`event: ${type}\ndata: ${JSON.stringify(data ?? {})}\n\n`);
  } catch {
    // the connection is closing: the "close" handler removes it
  }
};

export const send = (key, type, data) => {
  for (const res of streams.get(key) ?? []) write(res, type, data);
};

export const toParent = (parentId, type, data) => send(`parent:${parentId}`, type, data);
export const toDevice = (deviceId, type, data) => send(`device:${deviceId}`, type, data);

/** GET /api/v1/live (after auth("parent", "device")): keeps the response open and adds it to the list. */
export const openStream = (req, res) => {
  const key = req.user.role === "device" ? `device:${req.user.sub}` : `parent:${req.user.sub}`;
  res.set({
    "Content-Type": "text/event-stream",
    "Cache-Control": "no-cache, no-transform",
    Connection: "keep-alive",
    "X-Accel-Buffering": "no", // proxies (Render, nginx) must not hold the lines back
  });
  res.flushHeaders();
  res.write("retry: 3000\n\n");
  write(res, "hello", { at: Date.now() });
  if (!streams.has(key)) streams.set(key, new Set());
  streams.get(key).add(res);
  const ping = setInterval(() => res.write(": ping\n\n"), 20_000); // keeps the connection (and Wi-Fi routers) awake
  req.on("close", () => {
    clearInterval(ping);
    const set = streams.get(key);
    set?.delete(res);
    if (set?.size === 0) streams.delete(key);
  });
};

/** The child's parent + the child's phones (also the ones just unpaired, so they hear it at once). */
const whoToTell = async ({ childId, deviceId }) => {
  if (!childId && deviceId) {
    const d = await prisma.childDevice.findUnique({ where: { id: deviceId }, select: { childId: true } });
    childId = d?.childId;
  }
  if (!childId) return null;
  const child = await prisma.child.findUnique({
    where: { id: childId },
    select: { parentId: true, devices: { where: { OR: [{ revokedAt: null }, { id: deviceId ?? "" }] }, select: { id: true } } },
  });
  if (!child) return null;
  return { childId, parentId: child.parentId, devices: child.devices.map((d) => d.id) };
};

/**
 * After every successful change (POST/PUT/PATCH/DELETE answered < 400), tell the people who care:
 *  - a parent changed a child (/children/:id/…, /devices/:id) → that child's phones read the policy again,
 *    and the parent's other screens reload;
 *  - a child's phone sent something (/child/…) → the parent's screens reload.
 * Who to tell is looked up before the change runs, so deleting a child still reaches its phone.
 */
export const afterWrites = (req, res, next) => {
  if (req.method === "GET" || req.method === "OPTIONS" || req.method === "HEAD") return next();
  const url = req.originalUrl.split("?")[0];
  const childId = url.match(CHILD_URL)?.[1];
  const deviceId = url.match(DEVICE_URL)?.[1];
  const before = childId || deviceId ? whoToTell({ childId, deviceId }).catch(() => null) : null;

  res.on("finish", async () => {
    if (res.statusCode >= 400 || !req.user) return;
    try {
      if (req.user.role === "device") {
        const who = await whoToTell({ childId: req.device?.childId });
        if (who) toParent(who.parentId, "changed", { childId: who.childId });
        return;
      }
      // the parent's own account (phone, what the kids call them) → every child's phone reads the policy again
      if (req.user.role === "parent" && PARENT_URL.test(url)) {
        const phones = await prisma.childDevice.findMany({
          where: { revokedAt: null, child: { parentId: req.user.sub } },
          select: { id: true, childId: true },
        });
        for (const d of phones) {
          toDevice(d.id, "policy", {});
          toDevice(d.id, "changed", { childId: d.childId });
        }
        return;
      }
      const who = await before;
      if (!who || who.parentId !== req.user.sub) return; // only the child's own parent
      for (const id of who.devices) {
        toDevice(id, "policy", {});
        toDevice(id, "changed", { childId: who.childId });
      }
      toParent(who.parentId, "changed", { childId: who.childId });
    } catch (e) {
      console.error("live update not sent", e.message);
    }
  });
  next();
};
