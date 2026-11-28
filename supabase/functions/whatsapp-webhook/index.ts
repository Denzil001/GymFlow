// Supabase Edge Function: whatsapp-webhook
// Updates whatsapp_dispatches delivery state (sent -> delivered -> read / failed)
// from Meta Cloud API or Twilio status callbacks.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req) => {
  const url = new URL(req.url);

  // Meta webhook verification handshake
  if (req.method === "GET") {
    const mode = url.searchParams.get("hub.mode");
    const token = url.searchParams.get("hub.verify_token");
    const challenge = url.searchParams.get("hub.challenge");
    if (mode === "subscribe" && token === Deno.env.get("META_WA_VERIFY_TOKEN")) {
      return new Response(challenge ?? "", { status: 200 });
    }
    return new Response("Forbidden", { status: 403 });
  }

  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );

  const contentType = req.headers.get("content-type") ?? "";
  let messageId: string | null = null;
  let status: string | null = null;

  if (contentType.includes("application/x-www-form-urlencoded")) {
    const form = await req.formData();
    messageId = form.get("MessageSid")?.toString() ?? null;
    const rawStatus = form.get("MessageStatus")?.toString();
    if (rawStatus && ["queued", "sent", "delivered", "read", "failed"].includes(rawStatus)) {
      status = rawStatus;
    }
  } else {
    const body = await req.json();
    const statusObj = body?.entry?.[0]?.changes?.[0]?.value?.statuses?.[0];
    messageId = statusObj?.id ?? null;
    if (statusObj?.status && ["sent", "delivered", "read", "failed"].includes(statusObj.status)) {
      status = statusObj.status;
    }
  }

  if (messageId && status) {
    await supabase
      .from("whatsapp_dispatches")
      .update({ status, updated_at: new Date().toISOString() })
      .eq("provider_message_id", messageId);
  }

  return new Response(JSON.stringify({ ok: true }), {
    headers: { "Content-Type": "application/json" },
  });
});
