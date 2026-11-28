// Supabase Edge Function: send-whatsapp-reminders
// Vendor-agnostic dispatcher (supports Meta WhatsApp Cloud API & Twilio)
// Gated by active GymFlow monthly maintenance subscription.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface DispatchRequest {
  gymId: string;
  memberIds: string[];
  templateName?: string;
  customMessage?: string;
}

async function sendViaMetaCloud(phone: string, text: string) {
  const token = Deno.env.get("META_WA_ACCESS_TOKEN");
  const phoneNumberId = Deno.env.get("META_WA_PHONE_NUMBER_ID");
  if (!token || !phoneNumberId) {
    return { ok: false, error: "META_WA_ACCESS_TOKEN or META_WA_PHONE_NUMBER_ID not configured" };
  }
  const res = await fetch(`https://graph.facebook.com/v20.0/${phoneNumberId}/messages`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messaging_product: "whatsapp",
      to: phone.replace(/[^0-9]/g, ""),
      type: "text",
      text: { body: text },
    }),
  });
  const body = await res.json();
  if (!res.ok) return { ok: false, error: body?.error?.message ?? "Meta API error" };
  return { ok: true, providerMessageId: body?.messages?.[0]?.id ?? null };
}

async function sendViaTwilio(phone: string, text: string) {
  const sid = Deno.env.get("TWILIO_ACCOUNT_SID");
  const authToken = Deno.env.get("TWILIO_AUTH_TOKEN");
  const from = Deno.env.get("TWILIO_WHATSAPP_FROM");
  if (!sid || !authToken || !from) {
    return { ok: false, error: "Twilio WhatsApp env vars not configured" };
  }
  const params = new URLSearchParams({
    From: from.startsWith("whatsapp:") ? from : `whatsapp:${from}`,
    To: phone.startsWith("whatsapp:") ? phone : `whatsapp:${phone}`,
    Body: text,
  });
  const res = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${btoa(`${sid}:${authToken}`)}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: params.toString(),
  });
  const body = await res.json();
  if (!res.ok) return { ok: false, error: body?.message ?? "Twilio API error" };
  return { ok: true, providerMessageId: body?.sid ?? null };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405 });
  }

  try {
    const authHeader = req.headers.get("Authorization") ?? "";
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { global: { headers: { Authorization: authHeader } } },
    );

    const { data: { user }, error: authErr } = await supabase.auth.getUser();
    if (authErr || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401 });
    }

    const payload: DispatchRequest = await req.json();
    if (!payload.gymId || !Array.isArray(payload.memberIds) || payload.memberIds.length === 0) {
      return new Response(JSON.stringify({ error: "gymId and memberIds are required" }), { status: 400 });
    }

    const { data: gym, error: gymErr } = await supabase
      .from("gyms")
      .select("id, owner_id, name, whatsapp_provider, whatsapp_template")
      .eq("id", payload.gymId)
      .single();
    if (gymErr || !gym) {
      return new Response(JSON.stringify({ error: "Gym not found or access denied" }), { status: 404 });
    }

    // Verify active monthly maintenance subscription
    const { data: sub } = await supabase
      .from("saas_subscriptions")
      .select("status, whatsapp_quota_used, whatsapp_quota_limit")
      .eq("owner_id", gym.owner_id)
      .single();

    if (!sub || !["active", "grace"].includes(sub.status)) {
      return new Response(
        JSON.stringify({ error: "Monthly WhatsApp maintenance subscription is inactive", code: "SUBSCRIPTION_REQUIRED" }),
        { status: 402 },
      );
    }

    const { data: members } = await supabase
      .from("members")
      .select("id, full_name, phone_e164, monthly_fee, late_penalty, subscription_end_at, whatsapp_opt_in")
      .eq("gym_id", gym.id)
      .in("id", payload.memberIds);

    const results = [];
    const provider = gym.whatsapp_provider === "twilio" ? "twilio" : "meta_cloud";

    for (const m of members ?? []) {
      if (!m.whatsapp_opt_in) {
        results.push({ memberId: m.id, status: "skipped_opt_out" });
        continue;
      }
      const totalDue = Number(m.monthly_fee ?? 0) + Number(m.late_penalty ?? 0);
      const text = (payload.customMessage ?? gym.whatsapp_template)
        .replaceAll("{{member_name}}", m.full_name)
        .replaceAll("{{gym_name}}", gym.name)
        .replaceAll("{{amount}}", totalDue.toFixed(2))
        .replaceAll("{{days_label}}", `due since ${m.subscription_end_at}`);

      const sendResult = provider === "twilio"
        ? await sendViaTwilio(m.phone_e164, text)
        : await sendViaMetaCloud(m.phone_e164, text);

      await supabase.from("whatsapp_dispatches").insert({
        gym_id: gym.id,
        member_id: m.id,
        provider,
        template_name: payload.templateName ?? "payment_due_reminder",
        message_preview: text,
        provider_message_id: sendResult.ok ? sendResult.providerMessageId : null,
        status: sendResult.ok ? "sent" : "failed",
        error_message: sendResult.ok ? null : sendResult.error,
        sent_by: user.id,
      });

      results.push({ memberId: m.id, ok: sendResult.ok, error: sendResult.ok ? null : sendResult.error });
    }

    return new Response(JSON.stringify({ provider, dispatched: results.length, results }), {
      headers: { "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});
