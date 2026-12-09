// Description: Lets the apps find this laptop on any Wi-Fi or hotspot in under a second.
// An app sends "GOPLAY?" to everyone on the network (UDP broadcast, port 5001); the server answers "GOPLAY <port>".
// The apps still knock on every address if this answer does not come (see lib/server.dart in the apps).
import dgram from "node:dgram";

export const DISCOVERY_PORT = 5001;

export function startDiscovery(apiPort) {
  const socket = dgram.createSocket({ type: "udp4", reuseAddr: true });
  socket.on("message", (msg, from) => {
    if (msg.toString().trim() === "GOPLAY?") socket.send(`GOPLAY ${apiPort}`, from.port, from.address);
  });
  socket.on("error", (err) => {
    console.warn(`Phone discovery is off (UDP ${DISCOVERY_PORT}: ${err.message}). The apps will still search.`);
    socket.close();
  });
  socket.bind(DISCOVERY_PORT);
  return socket;
}
