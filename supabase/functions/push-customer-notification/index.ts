const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SECRET_KEYS_RAW = Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}";
let SUPABASE_SECRET_KEY = "";
try {
  const keys = JSON.parse(SECRET_KEYS_RAW);
  SUPABASE_SECRET_KEY = keys.default ?? Object.values(keys)[0] ?? "";
} catch {
  SUPABASE_SECRET_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
}

const FIREBASE_SERVICE_ACCOUNT_RAW = Deno.env.get("FIREBASE_SERVICE_ACCOUNT") ?? "";

function base64Url(value: string | Uint8Array): string {
  const bytes = typeof value === "string"
    ? new TextEncoder().encode(value)
    : value;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary)
    .replaceAll(" ", "").replaceAll(String.fromCharCode(10), "").replaceAll(String.fromCharCode(13), "").replaceAll(String.fromCharCode(9), "");
    .replaceAll("+", "-")
    .replaceAll("/", "_");
}

function pemToBytes(pem: string): Uint8Array {
  const base64 = pem
    .replaceAll(" ", "").replaceAll(String.fromCharCode(10), "").replaceAll(String.fromCharCode(13), "").replaceAll(String.fromCharCode(9), "");
    .replaceAll(" ", "").replaceAll(String.fromCharCode(10), "").replaceAll(String.fromCharCode(13), "").replaceAll(String.fromCharCode(9), "");
    .replaceAll(" ", "").replaceAll(String.fromCharCode(10), "").replaceAll(String.fromCharCode(13), "").replaceAll(String.fromCharCode(9), "");
  const binary = atob(base64);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

async function getFirebaseAccessToken(account: {
  client_email: string;
  private_key: string;
}): Promise<string> {
  const issuedAt = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: issuedAt,
    exp: issuedAt + 3600,
  }));
  const unsignedToken = header + "." + claims;
  const privateKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(account.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(unsignedToken),
  );
  const assertion = unsignedToken + "." + base64Url(new Uint8Array(signature));
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || !result.access_token) {
    throw new Error("Google OAuth token exchange failed: " + JSON.stringify(result));
  }
  return result.access_token as string;
}

Deno.serve(async (request: Request) => {
  if (request.method !== "POST") {
    return Response.json({ error: "Method not allowed" }, { status: 405 });
  }

  if (!SUPABASE_URL || !SUPABASE_SECRET_KEY ||
      request.headers.get("apikey") !== SUPABASE_SECRET_KEY) {
    return Response.json({ error: "Unauthorized webhook" }, { status: 401 });
  }

  let payload: Record<string, unknown>;
  try {
    payload = await request.json();
  } catch {
    return Response.json({ error: "Invalid JSON payload" }, { status: 400 });
  }

  if (payload.type !== "INSERT" || payload.schema !== "public" ||
      payload.table !== "customer_notifications") {
    return Response.json({ ignored: true, reason: "Unsupported database event" });
  }

  const record = payload.record as Record<string, unknown> | undefined;
  const customerId = String(record?.customer_id ?? "");
  const notificationId = String(record?.id ?? "");
  const title = String(record?.title ?? "Ksp Mitra Sejahtera").slice(0, 180);
  const body = String(record?.message ?? "Ada pembaruan untuk akun Anda.").slice(0, 3500);
  const notificationType = String(record?.notification_type ?? "info").slice(0, 60);

  if (!/^[0-9a-f-]{36}$/i.test(customerId) || !notificationId) {
    return Response.json({ error: "Notification record is incomplete" }, { status: 400 });
  }

  if (!FIREBASE_SERVICE_ACCOUNT_RAW) {
    console.error("Missing FIREBASE_SERVICE_ACCOUNT secret.");
    return Response.json({ error: "Push service is not configured" }, { status: 500 });
  }

  let account: { project_id: string; client_email: string; private_key: string };
  try {
    account = JSON.parse(FIREBASE_SERVICE_ACCOUNT_RAW);
  } catch {
    return Response.json({ error: "FIREBASE_SERVICE_ACCOUNT is not valid JSON" }, { status: 500 });
  }

  if (!account.project_id || !account.client_email || !account.private_key) {
    return Response.json({ error: "Firebase service account fields are incomplete" }, { status: 500 });
  }

  const tokenResponse = await fetch(
    SUPABASE_URL + "/rest/v1/device_push_tokens?user_id=eq." +
      encodeURIComponent(customerId) + "&select=token",
    { headers: { apikey: SUPABASE_SECRET_KEY, Accept: "application/json" } },
  );
  if (!tokenResponse.ok) {
    const detail = await tokenResponse.text();
    console.error("Could not read registered push tokens:", detail);
    return Response.json({ error: "Could not read registered device tokens" }, { status: 502 });
  }

  const devices = await tokenResponse.json() as Array<{ token: string }>;
  if (!devices.length) {
    return Response.json({ ok: true, sent: 0, reason: "No registered devices" });
  }

  const accessToken = await getFirebaseAccessToken(account);
  let sent = 0;
  let failed = 0;

  for (const device of devices) {
    const response = await fetch(
      "https://fcm.googleapis.com/v1/projects/" +
        encodeURIComponent(account.project_id) + "/messages:send",
      {
        method: "POST",
        headers: {
          Authorization: "Bearer " + accessToken,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: device.token,
            notification: { title, body },
            data: {
              notification_id: notificationId,
              notification_type: notificationType,
              title,
              message: body,
            },
            android: {
              priority: "HIGH",
              notification: {
                channel_id: "ksp_member_notifications",
                sound: "default",
              },
            },
          },
        }),
      },
    );

    if (response.ok) {
      sent++;
      continue;
    }

    failed++;
    const errorText = await response.text();
    console.error("FCM send failed:", errorText);

    let shouldDeleteToken = false;
    try {
      const errorBody = JSON.parse(errorText);
      shouldDeleteToken = (errorBody.error?.details ?? []).some(
        (detail: Record<string, unknown>) =>
          detail.errorCode === "UNREGISTERED",
      );
    } catch {
      // Keep the token if the FCM error response cannot be parsed.
    }

    if (shouldDeleteToken) {
      await fetch(
        SUPABASE_URL + "/rest/v1/device_push_tokens?token=eq." +
          encodeURIComponent(device.token) + "&user_id=eq." +
          encodeURIComponent(customerId),
        {
          method: "DELETE",
          headers: { apikey: SUPABASE_SECRET_KEY },
        },
      );
    }
  }

  return Response.json({ ok: failed === 0, sent, failed });
});
