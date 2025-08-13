type Env = {
  AI: Ai;
  DB: D1Database;
  KV: KVNamespace;
  R2_MEDIA: R2Bucket;
  R2_RAW: R2Bucket;
  R2_SNAP: R2Bucket;
  ROOM_HUB_DO: DurableObjectNamespace;
  Q_INGEST: Queue<any>;
  DEFAULT_MODEL: string;
  ADMIN_API_KEY: string;
  OPENAI_API_KEY?: string;
  ALLOWED_ORIGINS?: string;
};
