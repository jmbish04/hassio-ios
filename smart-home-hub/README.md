# Smart Home Hub

This repository contains the code for a production-grade Smart Home Hub, built on Cloudflare Workers.

## Features

-   **Backend Worker**: A Hono-based TypeScript worker with endpoints for webhooks, AI chat, recorder ingest, and more.
-   **Real-time Hub**: A WebSocket hub using Durable Objects for room-based communication.
-   **Storage**: Uses D1 for structured data, KV for configuration, and R2 for raw data.
-   **Push Notifications**: Integrated with Firebase Cloud Messaging (FCM) to send push notifications to clients.
-   **Rich Chat**: An OpenAI-compatible endpoint that can be extended with custom "cards" for rich content.
-   **Ops Agent**: A bash-based WebSocket client for remote operations.
-   **iOS Admin App**: A SwiftUI app for managing the hub.

## Deployment

This project is designed to be deployed via the included GitHub Actions workflow.

### 1. Create Cloudflare Resources

First, you need to create the necessary Cloudflare resources using Wrangler.

```bash
# Database
wrangler d1 create smart_home_hub

# Key-Value Namespace
wrangler kv:namespace create KV

# R2 Buckets
wrangler r2 bucket create smart-home-media
wrangler r2 bucket create smart-home-raw
wrangler r2 bucket create smart-home-snapshots

# Queue
wrangler queues create ingest-events
```

After running these commands, copy the `database_id` for your D1 database and the `id` for your KV namespace.

### 2. Update `wrangler.toml`

Open `backend-worker/wrangler.toml` and replace the placeholder values with the IDs you just created.

### 3. Set GitHub Secrets

For the GitHub Actions workflow to deploy your worker, you must configure the following secrets in your repository settings (under `Settings` > `Secrets and variables` > `Actions`):

-   `CF_API_TOKEN`: A Cloudflare API token with permissions to edit Workers, D1, KV, and R2.
-   `CF_ACCOUNT_ID`: Your Cloudflare account ID, found on the main dashboard.
-   `ADMIN_API_KEY`: A secure, random string that you create. This will be used to bootstrap the system and create other API keys.
-   `GCP_SA`: The full JSON content of a Google Cloud service account key with permissions for Firebase Cloud Messaging.

### 4. Push to `main`

Commit all your changes and push them to the `main` branch. The GitHub Action defined in `.github/workflows/deploy.yml` will automatically deploy the worker, apply database migrations, and set the necessary secrets.

## API Quickstart

Once deployed, you can interact with the API using `curl`. Replace `<your-worker-url>` with your worker's URL (e.g., `https://hassio.hacolby.workers.dev`).

**Health Check:**
```bash
curl -s https://<your-worker-url>/health
```

**Create a new API Key (requires ADMIN_API_KEY):**
```bash
curl -s -X POST https://<your-worker-url>/admin/api-keys \
  -H "authorization: Bearer YOUR_ADMIN_API_KEY" \
  -H "content-type: application/json" \
  -d '{"name":"test-key","scopes":["chat","ingest"]}'
```

**Ingest Recorder Data (requires 'ingest' scope):**
```bash
curl -s -X POST https://<your-worker-url>/ingest/recorder \
  -H "authorization: Bearer YOUR_NEW_API_KEY" \
  -H "content-type: application/json" \
  -d '[{"id":"evt-1","entity_id":"sensor.temp","ts":"2025-08-13T01:00:00Z","state":"72.1","attributes":"{}","last_changed":"2025-08-13T01:00:00Z","last_updated":"2025-08-13T01:00:00Z"}]'
```

**Chat (requires 'chat' scope):**
```bash
curl -s -X POST https://<your-worker-url>/v1/chat/completions \
  -H "authorization: Bearer YOUR_NEW_API_KEY" \
  -H "content-type: application/json" \
  -d '{"messages":[{"role":"user","content":"hello"}]}'
```
