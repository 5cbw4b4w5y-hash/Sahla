// Edge Function „push“: schickt eine Zeile aus push_queue über Firebase
// Cloud Messaging an alle Geräte der Empfänger. Aufruf nur aus der
// Datenbank (push_send) mit {id}; ohne gültige, ungesendete id passiert nichts.
import { createClient } from "npm:@supabase/supabase-js@2";

const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

type Account = { project_id: string; client_email: string; private_key: string };

function b64url(data: ArrayBuffer | string): string {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function accessToken(acc: Account): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const head = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = b64url(JSON.stringify({
    iss: acc.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const pem = acc.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const sig = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${head}.${claim}`),
  );
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${head}.${claim}.${b64url(sig)}`,
    }),
  });
  const j = await r.json();
  if (!j.access_token) throw new Error("oauth failed");
  return j.access_token;
}

Deno.serve(async (req) => {
  const { id } = await req.json().catch(() => ({}));
  if (typeof id !== "string") return new Response("bad", { status: 400 });

  // Nur frische Einträge: alte Hinweise nie nachträglich verschicken.
  // Markieren und Lesen in einem Schritt, damit nichts doppelt ankommt.
  const { data: q, error } = await db.from("push_queue")
    .update({ sent_at: new Date().toISOString() })
    .eq("id", id).is("sent_at", null)
    .gt("created_at", new Date(Date.now() - 10 * 60_000).toISOString())
    .select().maybeSingle();
  if (error) {
    console.error("push_queue", error.message);
    return new Response("db", { status: 500 });
  }
  if (!q) return new Response("none");

  const { data: tokens, error: tokenError } = await db.from("push_tokens")
    .select("token").in("user_id", q.user_ids);
  if (tokenError) {
    console.error("push_tokens", tokenError.message);
    return new Response("db", { status: 500 });
  }
  if (!tokens?.length) return new Response("no devices");

  const { data: raw } = await db.rpc("fcm_service_account");
  if (!raw) return new Response("no key", { status: 500 });
  const acc = JSON.parse(raw) as Account;
  const token = await accessToken(acc);

  let sent = 0;
  for (const { token: device } of tokens) {
    const r = await fetch(
      `https://fcm.googleapis.com/v1/projects/${acc.project_id}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: device,
            notification: { title: q.title, body: q.body },
            android: { priority: "high", notification: { color: "#007080" } },
          },
        }),
      },
    );
    if (r.ok) sent++;
    else {
      const detail = await r.text();
      if (r.status === 404 && detail.includes("UNREGISTERED")) {
        // Gerät abgemeldet oder App gelöscht.
        await db.from("push_tokens").delete().eq("token", device);
      } else {
        console.error("fcm", r.status, detail);
      }
    }
  }
  return new Response(`sent ${sent}`);
});
