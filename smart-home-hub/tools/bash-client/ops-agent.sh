#!/usr/bin/env bash
set -euo pipefail

: "${WORKER_WS_URL:?Need WORKER_WS_URL wss://.../ws?room=home}"
: "${API_KEY:?Need API_KEY}"
ROOM="${ROOM:-home}"
CLIENT_ID="${CLIENT_ID:-ops-$(hostname)-$RANDOM}"
HEARTBEAT_SEC="${HEARTBEAT_SEC:-20}"

if ! command -v websocat >/dev/null 2>&1; then
  echo "websocat not found. Install it first." >&2; exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "jq not found. Install it first." >&2; exit 1
fi

handle_msg() {
  local json="$1"
  local op; op=$(jq -r '.op // empty' <<<"$json")
  local id; id=$(jq -r '.id // empty' <<<"$json")
  case "$op" in
    "ops.exec")
      local cmd; cmd=$(jq -r '.data.cmd' <<<"$json")
      set +e; out=$(bash -lc "$cmd" 2>&1); rc=$?; set -e
      printf '{"type":"result","ack":"%s","from":"%s","data":{"rc":%d,"out":%s}}\n' "$id" "$CLIENT_ID" "$rc" "$(jq -Rs . <<<"$out")"
      ;;
    "ops.list_files")
      local dir; dir=$(jq -r '.data.dir // "/config"' <<<"$json")
      out=$(ls -la "$dir" 2>&1)
      printf '{"type":"result","ack":"%s","from":"%s","data":{"out":%s}}\n' "$id" "$CLIENT_ID" "$(jq -Rs . <<<"$out")"
      ;;
    "ops.read_file")
      local f; f=$(jq -r '.data.path' <<<"$json")
      printf '{"type":"result","ack":"%s","from":"%s","data":{"path":%s,"content":%s}}\n' "$id" "$CLIENT_ID" "$(jq -Rs . <<<"$f")" "$(jq -Rs . <"$f")"
      ;;
    "ops.write_file")
      local f; f=$(jq -r '.data.path' <<<"$json")
      local content; content=$(jq -r '.data.content' <<<"$json")
      printf "%s" "$content" > "$f"
      printf '{"type":"result","ack":"%s","from":"%s","data":{"ok":true,"path":%s}}\n' "$id" "$CLIENT_ID" "$(jq -Rs . <<<"$f")"
      ;;
    *) printf '{"type":"error","from":"%s","data":{"msg":"unknown op"}}\n' "$CLIENT_ID" ;;
  esac
}

(
  while true; do
    printf '{"type":"presence","from":"%s","role":"ops","room":"%s"}\n' "$CLIENT_ID" "$ROOM"
    sleep "$HEARTBEAT_SEC"
    printf '{"type":"heartbeat","from":"%s"}\n' "$CLIENT_ID"
  done
) | websocat -t -H="authorization: Bearer $API_KEY" "$WORKER_WS_URL&client_id=$CLIENT_ID&role=ops" \
  | while read -r line; do
      echo "← $line"
      if jq -e 'has("op")' >/dev/null 2>&1 <<<"$line"; then handle_msg "$line"; fi
    done
