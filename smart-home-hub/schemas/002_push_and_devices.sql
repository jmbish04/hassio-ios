CREATE TABLE IF NOT EXISTS devices (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL,
  user_label TEXT,
  platform TEXT NOT NULL,            -- "ios"
  fcm_token TEXT NOT NULL,
  topics TEXT,                       -- JSON array
  last_seen_at TEXT DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS notifications (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL,
  device_id TEXT,
  topic TEXT,
  title TEXT,
  body TEXT,
  data TEXT,                         -- JSON payload (deeplinks, action hints)
  created_at TEXT DEFAULT (datetime('now')),
  delivered_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_devices_tenant ON devices(tenant_id);
