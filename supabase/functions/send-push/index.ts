import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) return json({ error: "Sign-in required" }, 401);

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const publicKey = Deno.env.get("VAPID_PUBLIC_KEY")!;
    const privateKey = Deno.env.get("VAPID_PRIVATE_KEY")!;
    const subject = Deno.env.get("VAPID_SUBJECT") || "mailto:vincentdominic944@gmail.com";
    if (!supabaseUrl || !anonKey || !serviceKey || !publicKey || !privateKey) {
      return json({ error: "Push sender secrets are not configured" }, 503);
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false },
    });
    const { data: userData, error: authError } = await userClient.auth.getUser();
    if (authError || !userData.user) return json({ error: "Invalid session" }, 401);
    const userId = userData.user.id;

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false },
    });
    const body = await req.json();
    const type = body?.type;
    const id = body?.id;
    if (typeof id !== "string" || !["message", "support_reply", "support_customer"].includes(type)) {
      return json({ error: "Unsupported notification event" }, 400);
    }

    let recipientIds: string[] = [];
    let title = "Vin App";
    let message = "You have a new notification.";
    let url = "./";

    if (type === "message") {
      const { data, error } = await admin.from("messages")
        .select("id,sender_id,receiver_id,content")
        .eq("id", id).maybeSingle();
      if (error || !data || data.sender_id !== userId) return json({ error: "Message not found or not permitted" }, 403);
      recipientIds = [data.receiver_id];
      title = "New message";
      message = String(data.content || "You received a message").slice(0, 140);
      url = "./#messagesPage";
    } else if (type === "support_reply") {
      const { data: agent } = await admin.from("support_agents").select("user_id").eq("user_id", userId).maybeSingle();
      const { data, error } = await admin.from("support_messages")
        .select("id,user_id,sender_role,content").eq("id", id).maybeSingle();
      if (!agent || error || !data || data.sender_role !== "support") return json({ error: "Support reply not permitted" }, 403);
      recipientIds = [data.user_id];
      title = "Vin App Support replied";
      message = String(data.content || "You have a support reply").slice(0, 140);
      url = "./#supportPage";
    } else {
      const { data, error } = await admin.from("support_messages")
        .select("id,user_id,sender_role,content").eq("id", id).maybeSingle();
      if (error || !data || data.user_id !== userId || data.sender_role !== "customer") {
        return json({ error: "Support message not permitted" }, 403);
      }
      const { data: agents } = await admin.from("support_agents").select("user_id");
      recipientIds = (agents || []).map((agent: { user_id: string }) => agent.user_id);
      title = "New customer support message";
      message = String(data.content || "A customer needs help").slice(0, 140);
      url = "./#supportAdminPage";
    }

    if (!recipientIds.length) return json({ sent: 0, message: "No notification recipients are configured." });

    webpush.setVapidDetails(subject, publicKey, privateKey);
    const { data: subscriptions, error: subError } = await admin
      .from("push_subscriptions")
      .select("id,endpoint,p256dh,auth,user_id")
      .in("user_id", recipientIds);
    if (subError) return json({ error: "Could not load notification devices" }, 500);

    const results = await Promise.allSettled((subscriptions || []).map(async (sub) => {
      try {
        await webpush.sendNotification(
          { endpoint: sub.endpoint, keys: { p256dh: sub.p256dh, auth: sub.auth } },
          JSON.stringify({ title, body: message, url, tag: type + "-" + id }),
          { TTL: 60 * 60 * 12 },
        );
        return true;
      } catch (error) {
        const statusCode = (error as { statusCode?: number }).statusCode;
        if (statusCode === 404 || statusCode === 410) {
          await admin.from("push_subscriptions").delete().eq("id", sub.id);
        }
        throw error;
      }
    }));
    const sent = results.filter((result) => result.status === "fulfilled").length;
    return json({ sent, attempted: results.length });
  } catch (error) {
    console.error("send-push error:", error);
    return json({ error: "Unable to send push notification" }, 500);
  }
});
