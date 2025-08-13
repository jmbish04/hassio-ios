import { Hono } from "hono";
import { z } from "zod";
import { toEnvelope } from "../../schemas/cards/cards.schema";
import { cameraSnapshotTurn, energyChartTurn } from "../../schemas/cards/cards.helpers";
import { chatCompletions } from "./ai";
import { requireApiKey } from "./auth";
import { rateLimit } from "./ratelimit";

export { RoomHubDO } from "./room_hub_do";

const recorderStateSchema = z.object({
    id: z.string().min(1),
    entity_id: z.string().min(1),
    ts: z.string().datetime({ offset: true }),
    state: z.string(),
    attributes: z.string(), // Expects a JSON string
    last_changed: z.string().datetime({ offset: true }),
    last_updated: z.string().datetime({ offset: true }),
});
const recorderBatchSchema = z.array(recorderStateSchema);

const app = new Hono<{ Bindings: Env }>();

// CORS (simple)
app.use("*", async (c, next) => {
  const origin = c.req.header("origin") || "*";
  c.header("access-control-allow-origin", c.env.ALLOWED_ORIGINS || origin);
  c.header("access-control-allow-headers", "authorization,content-type,x-api-key");
  c.header("access-control-allow-methods", "GET,POST,OPTIONS");
  if (c.req.method === "OPTIONS") return c.text("", 204);
  await next();
});

// Rate limiting middleware
app.use('/admin/*', rateLimit({ limit: 20, windowSeconds: 60 }));
app.use('/v1/chat/completions', rateLimit({ limit: 60, windowSeconds: 60 }));
app.use('/chat/rich', rateLimit({ limit: 60, windowSeconds: 60 }));
app.use('/notify', rateLimit({ limit: 100, windowSeconds: 60 }));


app.get("/health", (c) => c.json({ ok: true, version: "0.1.0", region: c.env?.CF_REGION || "unknown", ts: Date.now() }));

app.post('/admin/api-keys', async (c) => {
    const authResponse = await requireApiKey(c, 'admin');
    if (authResponse) return authResponse;

    const { name, scopes } = await c.req.json<{ name: string, scopes: string[] }>();
    if (!name || !scopes || !Array.isArray(scopes)) {
        return c.json({ error: 'missing name or scopes' }, 400);
    }

    // Generate a new random API key. The prefix helps identify the key type.
    const apiKey = `shh_${crypto.randomUUID().replaceAll('-', '')}`;
    const hashBuffer = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(apiKey));
    const hashHex = Array.from(new Uint8Array(hashBuffer)).map(b => b.toString(16).padStart(2, '0')).join('');

    const id = crypto.randomUUID();
    const tenant_id = 'admin'; // Hardcoded for now, to be replaced with real tenancy later.

    try {
        await c.env.DB.prepare(
            "INSERT INTO api_keys (id, tenant_id, name, hash, scopes) VALUES (?, ?, ?, ?, ?)"
        ).bind(id, tenant_id, name, hashHex, JSON.stringify(scopes)).run();
    } catch (e: any) {
        // Basic error handling for unique constraint violation on 'hash' or other DB errors.
        if (e.message.includes('UNIQUE constraint failed')) {
            return c.json({ error: 'A key with this hash already exists, which should be statistically impossible. Please try again.' }, 500);
        }
        return c.json({ error: 'Database error', details: e.message }, 500);
    }

    // Return the raw key to the user ONCE. They are responsible for storing it securely.
    return c.json({ id, name, scopes, apiKey });
});

app.post("/webhook/:source", async (c) => {
  const authResponse = await requireApiKey(c, 'ingest');
  if (authResponse) return authResponse;

  const payload = await c.req.json().catch(async () => ({ raw: await c.req.text() }));
  const id = crypto.randomUUID();

  // Store raw payload to R2 (optional best-effort)
  try { await c.env.R2_RAW.put(`raw/${new Date().toISOString()}_${id}.json`, JSON.stringify(payload)); } catch {}

  // Broadcast via DO "home"
  try {
    const ns = c.env.ROOM_HUB_DO.idFromName("home");
    const stub = c.env.ROOM_HUB_DO.get(ns);
    await stub.fetch(new Request(new URL("/broadcast", c.req.url), { method: "POST", body: JSON.stringify({ type: "event", id, source: c.req.param("source"), payload }) }));
  } catch {}

  return c.json({ id, stored: true, enqueued: false, broadcast: "best-effort" }, 202);
});

// OpenAI-compatible
app.post("/v1/chat/completions", async (c) => {
    const authResponse = await requireApiKey(c, 'chat');
    if (authResponse) return authResponse;

    if (c.env.DIAGNOSTIC_MODE === "true" && c.req.query("diag") === "1") {
        return c.json({ status: "ok", message: "route is working" });
    }

    return chatCompletions(c.req.raw, c.env);
});

// WS → DO - Note: WebSocket connections require a different auth mechanism, like a token in the query param.
// This will be implemented separately. For now, it remains unauthenticated.
app.get("/ws", async (c) => {
  const room = c.req.query("room") || "home";
  const id = c.env.ROOM_HUB_DO.idFromName(room);
  const stub = c.env.ROOM_HUB_DO.get(id);
  return await stub.fetch(new Request(new URL("/connect", c.req.url), { headers: c.req.raw.headers }));
});

// Recorder minimal ingest/query
app.post("/ingest/recorder", async (c) => {
  const authResponse = await requireApiKey(c, 'ingest');
  if (authResponse) return authResponse;

  let batch = await c.req.json();
  // Ensure we have an array, so we can handle single object posts gracefully
  if (!Array.isArray(batch)) {
    batch = [batch];
  }

  const validation = recorderBatchSchema.safeParse(batch);
  if (!validation.success) {
    return c.json({ error: 'invalid payload', issues: validation.error.issues }, 400);
  }

  const validatedBatch = validation.data;
  if (validatedBatch.length === 0) {
      return c.json({ ok: true, received: 0 });
  }

  try {
    const stmts = validatedBatch.map(item =>
        c.env.DB.prepare(
            "INSERT OR REPLACE INTO recorder_states (id, entity_id, ts, state, attributes, last_changed, last_updated) VALUES (?, ?, ?, ?, ?, ?, ?)"
        ).bind(item.id, item.entity_id, item.ts, item.state, item.attributes, item.last_changed, item.last_updated)
    );
    await c.env.DB.batch(stmts);
  } catch (e: any) {
    return c.json({ error: 'Database batch insert failed', details: e.message }, 500);
  }

  return c.json({ ok: true, received: validatedBatch.length });
});

app.get("/recorder/query", async (c) => {
  const authResponse = await requireApiKey(c, 'query');
  if (authResponse) return authResponse;

  const entity = c.req.query("entity_id");
  const { results } = await c.env.DB.prepare("SELECT * FROM recorder_states WHERE entity_id = ? LIMIT 200").bind(entity).all();
  return c.json({ entity_id: entity, rows: results });
});

// Device register
app.post("/devices/register", async (c) => {
  const authResponse = await requireApiKey(c, 'admin');
  if (authResponse) return authResponse;

  const { token, platform = "ios", user_label, topics = ["home","alerts"] } = await c.req.json();
  if (!token) return c.text("missing token", 400);
  const id = crypto.randomUUID();
  await c.env.DB.prepare(
    "INSERT INTO devices (id, tenant_id, user_label, platform, fcm_token, topics, last_seen_at) VALUES (?,?,?,?,?,?,datetime('now'))"
  ).bind(id, "admin", user_label || null, platform, token, JSON.stringify(topics)).run();
  return c.json({ id, topics });
});

// Push notify (device or topic)
app.post("/notify", async (c) => {
  const authResponse = await requireApiKey(c, 'push');
  if (authResponse) return authResponse;

  const { device_id, topic, title, body, data = {} } = await c.req.json();
  let token: string | undefined;
  if (device_id) {
    const row = await c.env.DB.prepare("SELECT fcm_token FROM devices WHERE id = ?").bind(device_id).first<any>();
    if (!row?.fcm_token) return c.text("device not found", 404);
    token = row.fcm_token;
  }
  try {
    // @ts-ignore
    const { sendPush } = await import("./push");
    await sendPush(c.env, { token, topic, notification:{ title, body }, data });
  } catch (e) { return c.text(`push failed: ${String(e)}`, 500); }
  return c.json({ ok: true });
});

// Tesla/Garage signal intake
app.post("/signals/phone", async (c) => {
  const authResponse = await requireApiKey(c, 'ingest');
  if (authResponse) return authResponse;

  const { state } = await c.req.json(); // e.g. "BT_TESLA_MOVING"
  // TODO: persist + kick a small state machine; for now, broadcast
  const stub = c.env.ROOM_HUB_DO.get(c.env.ROOM_HUB_DO.idFromName("home"));
  await stub.fetch(new Request(new URL("/broadcast", c.req.url), { method:"POST", body: JSON.stringify({ type:"signal", state }) }));
  return c.json({ ok: true });
});

// /chat/rich (simple orchestrator that returns a turn with cards)
app.post("/chat/rich", async (c) => {
  const authResponse = await requireApiKey(c, 'chat');
  if (authResponse) return authResponse;

  const { prompt } = await c.req.json();

  if (/\bcamera|driveway|garage\b/i.test(prompt)) {
    // TODO: generate a presigned R2 URL via a signR2 function
    const url = "https://placekitten.com/g/400/200"; // Placeholder
    return c.json(cameraSnapshotTurn("Here’s the latest garage snapshot.", url));
  }

  if (/\bpower|energy|consumption\b/i.test(prompt)) {
    // TODO: query D1 for last 24h
    const labels = Array.from({ length: 24 }, (_, i) => `${String(i).padStart(2,"0")}:00`);
    const series = labels.map(() => Math.round(Math.random() * 100) / 10);
    return c.json(energyChartTurn("kWh (last 24h)", labels, series));
  }

  // fallback to raw model
  const body = { messages: [{ role: "user", content: prompt }] };
  const raw = await chatCompletions(new Request(c.req.url, { method: "POST", body: JSON.stringify(body) }), c.env).then(r => r.json());
  const txt = raw.choices?.[0]?.message?.content ?? "Sorry, I could not process that.";
  return c.json(toEnvelope({
    id: crypto.randomUUID(),
    role: "assistant",
    content: txt,
    cards: [],
  }));
});

export default app;
