// Edge Function „otp“: schickt einen Bestätigungscode aus otp_codes per
// WhatsApp Cloud API (Vorlage „siyaha_code“, Kategorie Authentication).
// Aufruf nur aus der Datenbank (request_code) mit {id}.
// Vault 'whatsapp_config': {"token": "...", "phone_number_id": "...",
//                           "template": "siyaha_code", "lang": "ar"}
import { createClient } from "npm:@supabase/supabase-js@2";

const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

Deno.serve(async (req) => {
  const { id } = await req.json().catch(() => ({}));
  if (typeof id !== "string") return new Response("bad", { status: 400 });

  const { data: c } = await db.from("otp_codes").select("*")
    .eq("id", id).is("sent_at", null).maybeSingle();
  if (!c) return new Response("none");
  await db.from("otp_codes").update({ sent_at: new Date().toISOString() })
    .eq("id", id);

  const { data: cfg } = await db.rpc("whatsapp_config");
  if (!cfg) return new Response("no config", { status: 500 });

  // 01xxxxxxxxx -> 201xxxxxxxxx
  const to = "20" + String(c.phone).replace(/^0/, "");
  const r = await fetch(
    `https://graph.facebook.com/v21.0/${cfg.phone_number_id}/messages`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${cfg.token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        messaging_product: "whatsapp",
        to,
        type: "template",
        template: {
          name: cfg.template ?? "siyaha_code",
          language: { code: cfg.lang ?? "ar" },
          components: [
            { type: "body", parameters: [{ type: "text", text: c.code }] },
            {
              type: "button",
              sub_type: "url",
              index: "0",
              parameters: [{ type: "text", text: c.code }],
            },
          ],
        },
      }),
    },
  );
  return new Response(await r.text(), { status: r.ok ? 200 : 502 });
});
