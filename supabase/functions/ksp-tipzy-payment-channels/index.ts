import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
});
const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

function serviceKey(): string {
  const direct = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SECRET_KEY");
  if (direct) return direct;
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      if (typeof parsed === "string") return parsed;
      for (const key of ["default", "service_role", "serviceRole"]) {
        if (typeof parsed?.[key] === "string" && parsed[key]) return parsed[key];
      }
      if (parsed && typeof parsed === "object") {
        const candidate = Object.values(parsed).find((value) => typeof value === "string" && value);
        if (typeof candidate === "string") return candidate;
      }
    } catch (_) {}
  }
  return "";
}

function extractChannels(body: any): any[] {
  const roots = [body?.result, body?.data, body];
  for (const root of roots) {
    if (Array.isArray(root)) {
      const country = root.find((item: any) => ["ID", "IDN", "INDONESIA"].includes(String(item?.code ?? item?.country_code ?? item?.name ?? "").toUpperCase()));
      if (Array.isArray(country?.channels)) return country.channels;
      if (root.some((item: any) => item?.code)) return root;
    }
    if (Array.isArray(root?.channels)) return root.channels;
    if (Array.isArray(root?.payment_channels)) return root.payment_channels;
    if (Array.isArray(root?.available_channels)) return root.available_channels;
    const countries = Array.isArray(root?.countries) ? root.countries : [];
    const indonesia = countries.find((item: any) =>
      ["ID", "IDN", "INDONESIA"].includes(String(item?.code ?? item?.country_code ?? item?.name ?? "").toUpperCase())
    );
    if (Array.isArray(indonesia?.channels)) return indonesia.channels;
  }
  return [];
}

function normalizeChannels(items: any[]): any[] {
  const seen = new Set<string>();
  return items.filter((item: any) => item && (item.code || item.channel_code))
    .map((item: any) => {
      const code = String(item.code ?? item.channel_code).trim().toUpperCase();
      const presentation = item.presentation ?? item.display ?? null;
      const logoValue = item.logo_url ?? item.icon_url ?? item.image_url ?? item.logo ?? item.icon ??
        presentation?.logo_url ?? presentation?.icon_url ?? presentation?.image_url ?? presentation?.logo ?? null;
      const logoUrl = typeof logoValue === "string" ? logoValue :
        (logoValue && typeof logoValue === "object" ? String(logoValue.url ?? logoValue.src ?? "") : "");
      return {
        code,
        label: String(item.label ?? item.name ?? item.channel_name ?? code),
        payment_category: item.payment_category ?? item.category ?? null,
        presentation,
        logo_url: /^https:\/\//i.test(logoUrl) ? logoUrl : null,
        requires_phone: item.requires_phone === true || item.phone_required === true || item.require_phone === true,
      };
    })
    .filter((item: any) => {
      if (!item.code || seen.has(item.code)) return false;
      seen.add(item.code);
      return true;
    });
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const authorization = req.headers.get("Authorization") ?? "";
    const jwt = authorization.toLowerCase().startsWith("bearer ") ? authorization.slice(7).trim() : "";
    if (!jwt) return json({ error: "Silakan login kembali." }, 401);

    const url = Deno.env.get("SUPABASE_URL") ?? "";
    const secret = serviceKey();
    const publicKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") || secret;
    const apiKey = Deno.env.get("TIPZY_API_KEY") ?? "";
    if (!url || !publicKey || !apiKey) return json({ error: "Konfigurasi pembayaran Tipzy belum tersedia." }, 503);

    const userClient = createClient(url, publicKey, {
      global: { headers: { Authorization: "Bearer " + jwt } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser();
    if (authError || !authData.user) return json({ error: "Sesi login tidak valid." }, 401);

    let providerError = "Tipzy belum merespons.";
    for (let attempt = 0; attempt < 2; attempt++) {
      try {
        const response = await fetch("https://api.tipzy.id/api/v1/gateway/payment-channels", {
          headers: { Authorization: "Bearer " + apiKey, "User-Agent": "KspMitraSejahtera/1.0", Accept: "application/json" },
          signal: AbortSignal.timeout(9000),
        });
        const raw = await response.text();
        let body: any = {};
        try { body = raw ? JSON.parse(raw) : {}; } catch (_) { body = { message: raw.slice(0, 200) }; }
        const channels = normalizeChannels(extractChannels(body));
        if (response.ok && channels.length) return json({ available: true, source: "tipzy", channels });
        providerError = "Tipzy HTTP " + response.status + ": " + String(body?.message ?? body?.error ?? "Kanal pembayaran belum tersedia").slice(0, 150);
      } catch (error) {
        providerError = error instanceof Error ? error.message : "Koneksi Tipzy gagal";
      }
      if (attempt === 0) await wait(400);
    }

    if (secret) {
      const admin = createClient(url, secret, { auth: { persistSession: false, autoRefreshToken: false } });
      const fallback: any[] = [];
      const seen = new Set<string>();
      const collect = (rows: any[]) => {
        for (const row of rows ?? []) {
          const code = String(row.payment_channel ?? "").trim().toUpperCase();
          if (!code || seen.has(code)) continue;
          seen.add(code);
          const instructions = row.payment_instructions && typeof row.payment_instructions === "object" ? row.payment_instructions : {};
          fallback.push({
            code,
            label: String(instructions.payment_channel_label ?? code),
            payment_category: instructions.payment_category ?? null,
            presentation: instructions.presentation ?? null,
            logo_url: instructions.logo_url ?? instructions.presentation?.logo_url ?? null,
            requires_phone: instructions.requires_phone === true,
          });
        }
      };
      const topups = await admin.from("member_wallet_topup_transactions")
        .select("payment_channel,payment_instructions").in("status", ["paid", "pending", "creating"])
        .order("created_at", { ascending: false }).limit(40);
      if (!topups.error) collect(topups.data ?? []);
      const creditPayments = await admin.from("tipzy_payment_transactions")
        .select("payment_channel,payment_instructions").in("status", ["paid", "pending", "creating"])
        .order("created_at", { ascending: false }).limit(40);
      if (!creditPayments.error) collect(creditPayments.data ?? []);
      if (fallback.length) {
        return json({
          available: true, source: "recent_successful_or_pending_transactions",
          warning: "Daftar Tipzy sedang terganggu. Metode yang pernah dipakai tetap ditampilkan untuk dicoba.",
          channels: fallback,
        });
      }
    }

    console.error("Tipzy payment channel list unavailable", providerError);
    return json({ available: false, error: "Metode pembayaran Tipzy sedang terganggu. Silakan coba kembali.", provider_status: providerError }, 503);
  } catch (error) {
    console.error("ksp-tipzy-payment-channels failed", error instanceof Error ? error.message : "unknown");
    return json({ error: "Tidak dapat memuat metode pembayaran. Silakan coba kembali." }, 500);
  }
});