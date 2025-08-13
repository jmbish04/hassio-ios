CREATE TABLE IF NOT EXISTS tenants (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  created_at TEXT DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS api_keys (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL,
  name TEXT NOT NULL,
  hash TEXT NOT NULL,
  scopes TEXT NOT NULL,
  created_at TEXT DEFAULT (datetime('now')),
  last_used_at TEXT
);
CREATE TABLE IF NOT EXISTS ws_clients (
  id TEXT PRIMARY KEY,
  tenant_id TEXT, room TEXT, role TEXT, last_seen_at TEXT, meta TEXT
);
CREATE TABLE IF NOT EXISTS events (
  id TEXT PRIMARY KEY,
  tenant_id TEXT, source TEXT, type TEXT, ts TEXT, room TEXT, payload TEXT
);
CREATE TABLE IF NOT EXISTS ops_commands (
  id TEXT PRIMARY KEY,
  tenant_id TEXT, target_client TEXT, op TEXT, args TEXT, status TEXT,
  created_at TEXT DEFAULT (datetime('now')), completed_at TEXT, result TEXT
);
CREATE TABLE IF NOT EXISTS recorder_states (
  id TEXT PRIMARY KEY,
  entity_id TEXT, ts TEXT, state TEXT, attributes TEXT, last_changed TEXT, last_updated TEXT
);
CREATE INDEX IF NOT EXISTS idx_rec_states_entity_ts ON recorder_states(entity_id, ts);
