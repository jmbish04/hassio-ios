/**
 * API Key Authentication Service
 *
 * This service handles API key validation against the D1 database.
 * It uses hashed keys for security and supports scope-based permissions.
 */

/**
 * Requires a valid API key with a specific scope for the request.
 *
 * @param req The incoming Request object.
 * @param env The Worker's environment object, containing the DB binding.
 * @param requiredScope The scope required for this specific operation (e.g., "ingest", "chat").
 * @throws {Response} Throws a 401 or 403 response if authentication fails.
 */
export async function requireApiKey(c: any, requiredScope: string) {
  const raw = c.req.header("authorization") || c.req.header("x-api-key");
  const key = raw?.toLowerCase().startsWith("bearer ") ? raw.slice(7) : raw || "";
  if (!key) {
    return c.json({ error: "missing api key" }, 401);
  }

  // Hash the provided key to compare with the stored hash
  const hashBuffer = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(key));
  const hashHex = Array.from(new Uint8Array(hashBuffer)).map(b => b.toString(16).padStart(2, '0')).join('');

  // Find the key in the database
  const apiKeyData = await c.env.DB.prepare("SELECT scopes FROM api_keys WHERE hash = ?").bind(hashHex).first<{ scopes: string }>();

  if (!apiKeyData) {
    // For bootstrapping, check the admin key from the environment if the key is not found in the DB.
    // This allows the first API key to be created via an admin-only endpoint later.
    if (c.env.ADMIN_API_KEY) {
        const adminKeyHashBuffer = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(c.env.ADMIN_API_KEY));
        const adminKeyHashHex = Array.from(new Uint8Array(adminKeyHashBuffer)).map(b => b.toString(16).padStart(2, '0')).join('');
        if (hashHex === adminKeyHashHex) {
            // Admin key has all scopes, so we can proceed.
            return;
        }
    }
    return c.json({ error: "forbidden" }, 403);
  }

  // Check if the key has the required scope. 'admin' scope grants all permissions.
  const scopes = JSON.parse(apiKeyData.scopes || '[]') as string[];
  if (!scopes.includes('admin') && !scopes.includes(requiredScope)) {
      return c.json({ error: `missing required scope: ${requiredScope}` }, 403);
  }

  // If authentication is successful, update the last_used_at timestamp.
  // This is a "fire-and-forget" operation, so we don't await it.
  c.executionCtx.waitUntil(
      c.env.DB.prepare("UPDATE api_keys SET last_used_at = datetime('now') WHERE hash = ?").bind(hashHex).run()
  );
}
