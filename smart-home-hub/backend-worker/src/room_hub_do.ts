export class RoomHubDO {
  state: DurableObjectState; env: Env;
  sockets = new Map<string, WebSocket>();
  ring: string[] = []; // last 200 frames
  constructor(state: DurableObjectState, env: Env) { this.state = state; this.env = env; }

  async fetch(req: Request) {
    const url = new URL(req.url);

    if (url.pathname === "/connect" && req.headers.get("upgrade") === "websocket") {
      const [client, server] = Object.values(new WebSocketPair()) as [WebSocket, WebSocket];
      const id = crypto.randomUUID(); server.accept(); this.sockets.set(id, server);

      server.addEventListener("message", (evt) => this.onMessage(id, String(evt.data)));
      server.addEventListener("close", () => this.sockets.delete(id));
      return new Response(null, { status: 101, webSocket: client });
    }

    if (url.pathname === "/broadcast" && req.method === "POST") {
      const payload = await req.text();
      this.broadcast(payload);
      return new Response("ok");
    }
    return new Response("RoomHubDO ok");
  }

  onMessage(id: string, data: string) {
    try {
      const obj = JSON.parse(data);
      if (obj?.type === "heartbeat") this.send(id, { type: "pong", ts: new Date().toISOString() });
      else if (obj?.type === "notify" || obj?.op) this.broadcast(JSON.stringify({ ...obj, from: id }));
      this.pushRing(data);
    } catch (e) { this.send(id, { type: "error", error: String(e) }); }
  }

  send(id: string, payload: unknown) {
    const ws = this.sockets.get(id); if (!ws) return;
    try { ws.send(JSON.stringify(payload)); } catch {}
  }

  broadcast(str: string) {
    this.pushRing(str);
    for (const ws of this.sockets.values()) try { ws.send(str); } catch {}
  }

  pushRing(str: string) { this.ring.push(str); if (this.ring.length > 200) this.ring.shift(); }
}
