// KickKecil: peringatan push berjadual (dipanggil oleh pg_cron setiap 5 minit).
// Hanya ibu bapa (owner/parent) terima. SOS bukan di sini.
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
const json = (b: unknown, status = 200) => new Response(JSON.stringify(b), { status, headers: { "Content-Type": "application/json" } });

type Fam = {
  id: string; due_date: string | null; remind_feed: boolean; feed_gap_min: number; remind_appt: boolean;
  kick_rem: string | null; quiet_on: boolean; quiet_start: string; quiet_end: string; tz: string;
};

// waktu tempatan keluarga: {ymd, minutes since midnight, midnight epoch ms}
function localNow(tz: string, now: Date) {
  const f = new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  const p = Object.fromEntries(f.formatToParts(now).map((x) => [x.type, x.value]));
  const ymd = `${p.year}-${p.month}-${p.day}`;
  const mins = (+p.hour) * 60 + (+p.minute);
  const asUTC = Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour, +p.minute);
  const offset = asUTC - Math.floor(now.getTime() / 60000) * 60000; // tz offset in ms
  const midnight = Date.UTC(+p.year, +p.month - 1, +p.day) - offset;
  return { ymd, mins, midnight };
}
const toMin = (t: string | null) => { if (!t) return null; const [h, m] = t.split(":").map(Number); return h * 60 + m; };
function inQuiet(f: Fam, mins: number) {
  if (!f.quiet_on) return false;
  const s = toMin(f.quiet_start)!, e = toMin(f.quiet_end)!;
  if (s === e) return false;
  return s < e ? mins >= s && mins < e : mins >= s || mins < e;
}
const hm = (ms: number) => { const m = Math.floor(ms / 60000), h = Math.floor(m / 60); return h ? `${h}j ${m % 60}m` : `${m}m`; };
const clock = (iso: string, tz: string) => new Intl.DateTimeFormat("ms-MY", { timeZone: tz, hour: "numeric", minute: "2-digit" }).format(new Date(iso));
const dayName = (iso: string, tz: string) => new Intl.DateTimeFormat("ms-MY", { timeZone: tz, weekday: "long", day: "numeric", month: "short" }).format(new Date(iso));

async function claim(family_id: string, key: string) {
  const { error } = await admin.from("reminder_log").insert({ family_id, key });
  return !error; // false bila dah pernah dihantar (konflik PK)
}

Deno.serve(async (req) => {
  try {
    const { data: sec, error: secErr } = await admin.from("app_secrets").select("value").eq("name", "cron").single();
    const hdr = req.headers.get("x-cron-secret") || "";
    if (!sec || hdr !== sec.value.secret)
      return json({ error: "forbidden", diag: { hasKey: svc.length > 0, keyKind: svc.slice(0, 7), secRead: !!sec, secErr: secErr?.message || null, hdrLen: hdr.length } }, 403);
    const { data: vk } = await admin.from("app_secrets").select("value").eq("name", "vapid").maybeSingle();
    if (!vk?.value?.publicKey) return json({ ok: true, note: "no vapid yet" });
    webpush.setVapidDetails("mailto:zuhairiz997@gmail.com", vk.value.publicKey, vk.value.privateKey);

    const now = new Date();
    const { data: fams } = await admin.from("families").select("id,due_date,remind_feed,feed_gap_min,remind_appt,kick_rem,quiet_on,quiet_start,quiet_end,tz");
    let sent = 0;
    for (const f of (fams || []) as Fam[]) {
      const tz = f.tz || "Asia/Kuala_Lumpur";
      const L = localNow(tz, now);
      const quiet = inQuiet(f, L.mins);
      const msgs: { key: string; title: string; body: string; url: string }[] = [];

      // 1) susu terlewat
      if (f.remind_feed && !quiet) {
        const { data: last } = await admin.from("baby_events").select("id,type,start_at,end_at,data").eq("family_id", f.id).in("type", ["breast", "bottle"]).order("start_at", { ascending: false }).limit(1);
        const ev = last?.[0];
        if (ev && ev.end_at !== null) {
          const gap = (f.feed_gap_min || 180) * 60000, since = now.getTime() - Date.parse(ev.start_at);
          if (since >= gap && since < gap + 6 * 3600e3) {
            const what = ev.type === "bottle" ? `Botol ${ev.data?.ml || ""} ml` : `Susu badan`;
            msgs.push({ key: "feed:" + ev.id, title: "🍼 Masa susu?", body: `Dah ${hm(since)} sejak susu terakhir (${what}, ${clock(ev.start_at, tz)}).`, url: "/kickkecil/" });
          }
        }
      }
      // 2) temujanji: sehari sebelum & 2 jam sebelum
      if (f.remind_appt && !quiet) {
        const { data: ap } = await admin.from("family_items").select("id,title,start_at").eq("family_id", f.id).eq("kind", "appt")
          .gte("start_at", now.toISOString()).lte("start_at", new Date(now.getTime() + 25 * 3600e3).toISOString());
        for (const a of ap || []) {
          const left = Date.parse(a.start_at) - now.getTime();
          const place = a.title ? ` · ${a.title}` : "";
          if (left <= 2 * 3600e3) msgs.push({ key: "appt2h:" + a.id, title: "🗓️ Temujanji tak lama lagi", body: `Pukul ${clock(a.start_at, tz)}${place}.`, url: "/kickkecil/" });
          else if (left <= 24 * 3600e3) msgs.push({ key: "appt1d:" + a.id, title: "🗓️ Temujanji esok", body: `${dayName(a.start_at, tz)}, ${clock(a.start_at, tz)}${place}.`, url: "/kickkecil/" });
        }
      }
      // 3) kira tendangan harian (sebelum tarikh jangka sahaja)
      const km = toMin(f.kick_rem);
      if (km !== null && !quiet && L.mins >= km && (!f.due_date || f.due_date >= L.ymd)) {
        const { count } = await admin.from("kick_sessions").select("id", { count: "exact", head: true }).eq("family_id", f.id).gte("start_ms", L.midnight);
        if (!count) msgs.push({ key: "kick:" + L.ymd, title: "💗 Masa kira tendangan", body: "Belum ada kiraan hari ini. Cari tempat selesa dan mula sesi.", url: "/kickkecil/" });
      }
      if (!msgs.length) continue;

      const { data: mem } = await admin.from("family_members").select("user_id,role").eq("family_id", f.id).in("role", ["owner", "parent"]);
      const ids = (mem || []).map((m) => m.user_id);
      if (!ids.length) continue;
      const { data: subs } = await admin.from("push_subscriptions").select("*").in("user_id", ids);
      if (!subs?.length) continue;
      for (const m of msgs) {
        if (!(await claim(f.id, m.key))) continue;
        const payload = JSON.stringify({ title: m.title, body: m.body, tag: m.key, url: m.url });
        for (const s of subs) {
          try {
            await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, { TTL: 1800, urgency: "normal" });
            sent++;
          } catch (e) {
            const code = (e as { statusCode?: number }).statusCode;
            if (code === 404 || code === 410) await admin.from("push_subscriptions").delete().eq("endpoint", s.endpoint);
          }
        }
      }
    }
    // buang log lama (> 14 hari)
    await admin.from("reminder_log").delete().lt("sent_at", new Date(now.getTime() - 14 * 864e5).toISOString());
    return json({ ok: true, sent });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
