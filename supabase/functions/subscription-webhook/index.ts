// Supabase Edge Function: subscription-webhook
// Updates GymFlow monthly maintenance subscription status from Razorpay or Stripe webhooks.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );

  const event = await req.json();
  const providerSubId =
    event?.payload?.subscription?.entity?.id ??
    event?.data?.object?.id ??
    null;

  if (!providerSubId) {
    return new Response(JSON.stringify({ ignored: true }), { status: 200 });
  }

  const eventType = String(event?.event ?? event?.type ?? "");
  let nextStatus: string | null = null;
  if (eventType.includes("activated") || eventType.includes("paid") || eventType.includes("succeeded")) {
    nextStatus = "active";
  } else if (eventType.includes("halted") || eventType.includes("past_due") || eventType.includes("failed")) {
    nextStatus = "past_due";
  } else if (eventType.includes("cancelled") || eventType.includes("deleted")) {
    nextStatus = "canceled";
  }

  if (nextStatus) {
    await supabase
      .from("saas_subscriptions")
      .update({ status: nextStatus, updated_at: new Date().toISOString() })
      .eq("provider_subscription_id", providerSubId);
  }

  return new Response(JSON.stringify({ ok: true, status: nextStatus }), {
    headers: { "Content-Type": "application/json" },
  });
});
