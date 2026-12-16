// KickKecil: hantar push notification kecemasan kepada ahli keluarga.
// Kunci VAPID dijana sekali dan disimpan dalam jadual app_secrets (hanya server boleh baca).
import { createClient } from "npm:@supabase/supabase-js@2.49.4";
import webpush from "npm:web-push@3.6.7";

const url = Deno.env.get("SUPABASE_URL")!;
const svc =
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ||
  (() => {
    try {
      const j = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}");
      return (Object.values(j)[0] as string) || "";
    } catch {
      return "";
    }
  })();
const admin = createClient(url, svc, { auth: { persistSession: false } });

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });

const LABEL: Record<string, string> = {
  labor: "Nak bersalin",
  water: "Air ketuban pecah",
  bleed: "Pendarahan",
  call: "Tolong call saya",
  other: "Kecemasan",
};

async function vapid() {
  const { data } = await admin.from("app_secrets").select("value").eq("name", "vapid").maybeSingle();
  if (data?.value?.publicKey) return data.value as { publicKey: string; privateKey: string };
  const k = webpush.generateVAPIDKeys();
  await admin.from("app_secrets").upsert({ name: "vapid", value: k }, { onConflict: "name", ignoreDuplicates: true });
  const { data: d2 } = await admin.from("app_secrets").select("value").eq("name", "vapid").single();
  return d2!.value as { publicKey: string; privateKey: string };
}

async function internalSecret() {
  const { data } = await admin.from("app_secrets").select("value").eq("name", "internal").maybeSingle();
  if (data?.value?.s) return data.value.s as string;
  const v = { s: crypto.randomUUID() + crypto.randomUUID() };
  await admin.from("app_secrets").upsert({ name: "internal", value: v }, { onConflict: "name", ignoreDuplicates: true });
  const { data: d2 } = await admin.from("app_secrets").select("value").eq("name", "internal").single();
  return d2!.value.s as string;
}
const TOTAL_MS = 5 * 60 * 1000; // ulang selama 5 minit
const EVERY_MS = 3000; // setiap 3 saat
const SLICE_MS = 110000; // satu fungsi jalan ~110 saat, kemudian sambung dengan fungsi baru

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const body = await req.json().catch(() => ({}));
    // Sambungan dalaman (fungsi panggil diri sendiri untuk teruskan ulangan)
    const cont = req.headers.get("x-kk-internal");
    let user: { id: string } | null = null;
    if (cont) {
      if (cont !== (await internalSecret())) return json({ error: "unauthorized" }, 401);
    } else {
      const jwt = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
      const { data: u } = await admin.auth.getUser(jwt);
      user = u?.user ?? null;
      if (!user) return json({ error: "unauthorized" }, 401);
    }
    const keys = await vapid();
    if (body.action === "vapid") return json({ publicKey: keys.publicKey });

    if (body.action === "alert" && body.alert_id) {
      const { data: al } = await admin.from("alerts").select("*").eq("id", body.alert_id).single();
      if (!al) return json({ error: "not found" }, 404);
      const { data: mem } = await admin.from("family_members").select("user_id,display_name").eq("family_id", al.family_id);
      if (!cont && (!mem?.some((m) => m.user_id === user!.id) || al.created_by !== user!.id)) return json({ error: "forbidden" }, 403);
      const from = al.created_by as string;
      const sender = (mem?.find((m) => m.user_id === from)?.display_name || "Ahli keluarga").split(" ")[0];
      const targets = (mem || []).filter((m) => m.user_id !== from).map((m) => m.user_id);
      if (!targets.length) return json({ sent: 0 });
      webpush.setVapidDetails("mailto:zuhairiz997@gmail.com", keys.publicKey, keys.privateKey);
      const title = "🚨 KECEMASAN: " + (LABEL[al.kind] || "Kecemasan");
      // Hantar satu pusingan kepada ahli yang belum tekan "Saya nampak"
      const round = async (n: number) => {
        const { data: cur } = await admin.from("alerts").select("ack_by,resolved_at").eq("id", al.id).single();
        if (!cur || cur.resolved_at) { console.log("SOS", al.id, "round", n, "stop: resolved"); return -1; }
        const acked: string[] = cur.ack_by || [];
        const left = targets.filter((t) => !acked.includes(t));
        if (!left.length) { console.log("SOS", al.id, "round", n, "stop: all acked"); return -1; }
        const { data: subs } = await admin.from("push_subscriptions").select("*").in("user_id", left);
        // Android/Chrome (FCM): satu notifikasi yang diganti dan bergetar semula. iPhone (Apple): notifikasi baru setiap kali.
        const payload = (apple: boolean) => JSON.stringify({
          title: n > 1 ? title + " (" + n + ")" : title,
          body: sender + " perlukan bantuan sekarang. Buka KickKecil dan tekan Saya nampak.",
          tag: "alert-" + al.id + "-" + (apple ? n : 0),
          url: "/kickkecil/?alert=" + al.id,
        });
        let sent = 0;
        await Promise.all((subs || []).map(async (s) => {
          try {
            await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload(s.endpoint.includes("push.apple.com")), { TTL: 120, urgency: "high" });
            sent++;
          } catch (e) {
            const code = (e as { statusCode?: number }).statusCode;
            if (code === 404 || code === 410) await admin.from("push_subscriptions").delete().eq("endpoint", s.endpoint);
          }
        }));
        console.log("SOS", al.id, "round", n, "left", left.length, "devices", (subs || []).length, "sent", sent);
        return sent;
      };
      const t0: number = cont ? Number(body.t0) : Date.now();
      let n: number = cont ? Number(body.n) : 1;
      if (cont && Date.now() - t0 > TOTAL_MS) return json({ done: true });
      const sent = await round(n);
      // Ulang setiap 3 saat selama 5 minit sampai semua tekan "Saya nampak" atau SOS selesai.
      // Satu fungsi hanya boleh hidup ~150 saat, jadi selepas ~110 saat ia panggil fungsi baru untuk sambung.
      const sliceStart = Date.now();
      const repeat = (async () => {
        if (sent < 0) return;
        while (Date.now() - t0 < TOTAL_MS) {
          await new Promise((r) => setTimeout(r, EVERY_MS));
          n++;
          if (Date.now() - sliceStart > SLICE_MS) {
            console.log("SOS", al.id, "continue at round", n);
            await fetch(url + "/functions/v1/send-alert", {
              method: "POST",
              headers: { "Content-Type": "application/json", apikey: Deno.env.get("SUPABASE_ANON_KEY") || "", "x-kk-internal": await internalSecret() },
              body: JSON.stringify({ action: "alert", alert_id: al.id, t0, n }),
            }).catch((e) => console.log("SOS continue failed", String(e)));
            return;
          }
          if ((await round(n)) < 0) break;
        }
      })();
      // @ts-ignore EdgeRuntime ada dalam Supabase Edge Functions
      if (typeof EdgeRuntime !== "undefined") EdgeRuntime.waitUntil(repeat);
      return json({ sent });
    }
    return json({ error: "bad request" }, 400);
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
