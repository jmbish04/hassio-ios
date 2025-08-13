type FcmMessage = {
  token?: string;
  topic?: string;
  notification?: { title?: string; body?: string };
  data?: Record<string,string>;
};

async function getGcpAccessToken(env: Env): Promise<string> {
  // Service account JWT → OAuth2 Access Token for FCM v1
  // Store service account JSON in secret: GCP_SA (stringified JSON)
  const sa = JSON.parse(env.GCP_SA || "{}");
  const now = Math.floor(Date.now()/1000);
  const header = btoa(JSON.stringify({ alg:"RS256", typ:"JWT" }));
  const claim = btoa(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600
  }));
  const toSign = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(sa.private_key.replace(/-----.*?-----/g,"").replace(/\s+/g,"")), c=>c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(toSign));
  const jwt = `${toSign}.${btoa(String.fromCharCode(...new Uint8Array(sig)))}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-w-form-urlencoded" },
    body: new URLSearchParams({ grant_type:"urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: jwt })
  });
  const j = await res.json() as any;
  if (!j.access_token) throw new Error("GCP token failed");
  return j.access_token;
}

export async function sendPush(env: Env, msg: FcmMessage) {
  const token = await getGcpAccessToken(env);
  const projectId = JSON.parse(env.GCP_SA || "{}").project_id;
  const url = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;
  const body = { message: { token: msg.token, topic: msg.topic, notification: msg.notification, data: msg.data } };
  const res = await fetch(url, {
    method: "POST",
    headers: { authorization: `Bearer ${token}`, "content-type":"application/json" },
    body: JSON.stringify(body)
  });
  if (!res.ok) throw new Error(`FCM send failed ${res.status}`);
}
