import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
});
const safe = (value: unknown, fallback: string, max = 120) =>
  String(value ?? "").trim().replace(/[\r\n\t]/g, " ").slice(0, max) || fallback;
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

function toIso(value: unknown): string | null {
  if (!value) return null;
  const date = new Date(String(value));
  return Number.isNaN(date.getTime()) ? null : date.toISOString();
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  let admin: any = null;
  let created: any = null;
  try {
    const authorization = req.headers.get("Authorization") ?? "";
    const jwt = authorization.toLowerCase().startsWith("bearer ") ? authorization.slice(7).trim() : "";
    if (!jwt) return json({ error: "Silakan login kembali." }, 401);

    const url = Deno.env.get("SUPABASE_URL") ?? "";
    const secret = serviceKey();
    const publicKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") || secret;
    const apiKey = Deno.env.get("TIPZY_API_KEY") ?? "";
    if (!url || !secret || !publicKey || !apiKey) return json({ error: "Konfigurasi pembayaran Tipzy belum tersedia." }, 503);

    const userClient = createClient(url, publicKey, {
      global: { headers: { Authorization: "Bearer " + jwt } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser();
    if (authError || !authData.user) return json({ error: "Sesi login tidak valid." }, 401);
    const user = authData.user;
    const input = await req.json();
    const amount = Number(input.amount);
    const channel = String(input.payment_channel ?? "").trim().toUpperCase();
    if (!Number.isSafeInteger(amount) || amount < 1000) return json({ error: "Nominal minimal top up Rp1.000." }, 400);
    if (!channel) return json({ error: "Pilih metode pembayaran Tipzy." }, 400);

    admin = createClient(url, secret, { auth: { persistSession: false, autoRefreshToken: false } });
    let selected: any = null;
    let providerStatus = "Tipzy belum merespons.";
    for (let attempt = 0; attempt < 2 && !selected; attempt++) {
      try {
        const response = await fetch("https://api.tipzy.id/api/v1/gateway/payment-channels", {
          headers: { Authorization: "Bearer " + apiKey, "User-Agent": "KspMitraSejahtera/1.0", Accept: "application/json" },
          signal: AbortSignal.timeout(9000),
        });
        const raw = await response.text();
        let body: any = {};
        try { body = raw ? JSON.parse(raw) : {}; } catch (_) { body = { message: raw.slice(0, 200) }; }
        const channels = extractChannels(body);
        if (response.ok && channels.length) {
          selected = channels.find((item: any) => String(item?.code ?? item?.channel_code ?? "").trim().toUpperCase() === channel) ?? null;
        }
        providerStatus = "Tipzy HTTP " + response.status;
      } catch (error) {
        providerStatus = error instanceof Error ? error.message : "Koneksi Tipzy gagal";
      }
      if (!selected && attempt === 0) await wait(400);
    }

    if (!selected) {
      const previousTopup = await admin.from("member_wallet_topup_transactions")
        .select("payment_channel,payment_instructions").eq("payment_channel", channel)
        .in("status", ["paid", "pending", "creating"])
        .order("created_at", { ascending: false }).limit(1).maybeSingle();
      const previousCredit = previousTopup.data ? null : await admin.from("tipzy_payment_transactions")
        .select("payment_channel,payment_instructions").eq("payment_channel", channel)
        .in("status", ["paid", "pending", "creating"])
        .order("created_at", { ascending: false }).limit(1).maybeSingle();
      const previous = previousTopup.data ?? previousCredit?.data;
      if (previous) {
        const instructions = previous.payment_instructions && typeof previous.payment_instructions === "object" ? previous.payment_instructions : {};
        selected = {
          code: channel,
          label: instructions.payment_channel_label ?? channel,
          requires_phone: instructions.requires_phone === true,
          payment_category: instructions.payment_category ?? null,
          presentation: instructions.presentation ?? null,
        };
        console.warn("Using previously used Tipzy channel after live channel lookup failed", providerStatus);
      }
    }
    if (!selected) return json({ error: "Metode Tipzy belum dapat diverifikasi. Silakan coba beberapa saat lagi." }, 503);

    const { data: profile, error: profileError } = await admin.from("profiles")
      .select("full_name,phone").eq("id", user.id).maybeSingle();
    if (profileError) console.error("Topup profile lookup failed", profileError.message);
    const phone = safe(input.phone, String(profile?.phone ?? ""), 30);
    const requiresPhone = selected.requires_phone === true || selected.phone_required === true || selected.require_phone === true;
    if (requiresPhone && !phone) return json({ error: "Nomor HP wajib diisi untuk metode ini." }, 400);

    const { data: inserted, error: insertError } = await admin.from("member_wallet_topup_transactions")
      .insert({ customer_id: user.id, payment_channel: channel, amount, status: "creating" })
      .select("*").single();
    if (insertError || !inserted) {
      console.error("Topup transaction insert failed", insertError?.message ?? "empty insert result");
      return json({ error: "Transaksi top up belum dapat disiapkan." }, 500);
    }
    created = inserted;

    const payload: Record<string, unknown> = {
      name: safe(profile?.full_name ?? user.email?.split("@")[0], "Anggota Ksp Mitra Sejahtera"),
      email: safe(user.email ?? "", "member@kspmitra.id"),
      amount,
      payment_channel: channel,
      payment_country: "ID",
      message: "Top Up Simpanan Ksp Mitra Sejahtera - " + String(inserted.transaction_number ?? inserted.id),
      notify_overlay: false,
    };
    if (requiresPhone) payload.phone = phone;

    const response = await fetch("https://api.tipzy.id/api/v1/gateway/transactions", {
      method: "POST",
      headers: {
        Authorization: "Bearer " + apiKey,
        "User-Agent": "KspMitraSejahtera/1.0",
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(20000),
    });
    const raw = await response.text();
    let body: any = {};
    try { body = raw ? JSON.parse(raw) : {}; } catch (_) { body = { message: raw.slice(0, 250) }; }
    const result = body?.result ?? body?.data ?? {};
    const providerId = String(result.transaction_id ?? result.id ?? "").trim();
    const paymentUrl = String(result.payment_url ?? result.payment_checkout_url ?? result.ewallet_redirect_url ?? result.checkout_url ?? "").trim();
    const accepted = body?.success === true || result?.success === true || (response.ok && !!providerId && paymentUrl.startsWith("https://"));
    if (!response.ok || !accepted || !providerId || !paymentUrl.startsWith("https://")) {
      const reason = safe(result?.message ?? result?.error ?? body?.message ?? body?.error ?? ("Tipzy HTTP " + response.status), "Tipzy gagal membuat transaksi.", 220);
      console.error("Tipzy topup create rejected", JSON.stringify({
        http_status: response.status, content_type: response.headers.get("content-type"), reason,
      }));
      await admin.from("member_wallet_topup_transactions").update({
        status: "failed", failure_reason: reason, updated_at: new Date().toISOString(),
      }).eq("id", inserted.id);
      return json({ error: "Tipzy belum berhasil membuat pembayaran: " + reason }, 503);
    }

    const expires = toIso(result.payment_expires_at ?? result.expires_at);
    const instructions = {
      payment_channel_label: result.payment_channel_label ?? selected.label ?? channel,
      payment_category: result.payment_category ?? selected.payment_category ?? null,
      instrument_type: result.instrument_type ?? null,
      presentation: result.presentation ?? selected.presentation ?? null,
      qr_url: result.qr_url ?? null,
      status_page_url: result.status_page_url ?? null,
      payment_total_idr: result.payment_total_idr ?? amount,
      payment_fee_idr: result.payment_fee_idr ?? 0,
      requires_phone: requiresPhone,
    };
    const { data: updated, error: updateError } = await admin.from("member_wallet_topup_transactions").update({
      tipzy_transaction_id: providerId,
      status: String(result.status ?? "pending").toLowerCase() === "pending" ? "pending" : "creating",
      payment_url: paymentUrl,
      payment_checkout_url: result.payment_checkout_url ?? result.ewallet_redirect_url ?? result.checkout_url ?? null,
      qr_string: result.qr_string ?? null,
      virtual_account_number: result.virtual_account_number ?? null,
      payment_code: result.payment_code ?? null,
      expires_at: expires,
      payment_instructions: instructions,
      updated_at: new Date().toISOString(),
    }).eq("id", inserted.id).select("*").single();
    if (updateError || !updated) {
      console.error("Topup payment details save failed", updateError?.message ?? "empty update result");
      return json({ error: "Pembayaran telah dibuat, tetapi detailnya belum tersimpan. Hubungi Admin sebelum mencoba ulang." }, 500);
    }
    return json({ transaction: updated, reused: false });
  } catch (error) {
    if (admin && created) {
      await admin.from("member_wallet_topup_transactions").update({
        status: "failed", failure_reason: "Gagal menyiapkan transaksi.", updated_at: new Date().toISOString(),
      }).eq("id", created.id);
    }
    console.error("ksp-tipzy-create-topup failed", error instanceof Error ? error.message : "unknown");
    return json({ error: "Pembayaran belum dapat dibuat. Periksa koneksi lalu coba kembali." }, 500);
  }
});