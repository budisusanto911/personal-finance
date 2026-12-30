// Supabase Edge Function: ai-chat
// Provider-agnostic OpenAI-compatible orchestrator (default: NVIDIA NIM)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import { RouterAIResponse, validateRouterResponse } from "./schema.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const AI_BASE_URL = (
  Deno.env.get("AI_BASE_URL") ?? "https://integrate.api.nvidia.com/v1"
).replace(/\/+$/, "");
const AI_API_KEY = Deno.env.get("AI_API_KEY") ?? "";
const AI_CHAT_MODEL =
  Deno.env.get("AI_CHAT_MODEL") ?? "qwen/qwen2.5-72b-instruct";
const AI_VISION_MODEL =
  Deno.env.get("AI_VISION_MODEL") ?? "nvidia/nemotron-nano-12b-v2-vl";

const FREE_MONTHLY_INSIGHT_LIMIT = 10;
const FREE_MONTHLY_SCAN_LIMIT = 3;

function personaInstruction(persona: string): string {
  switch (persona) {
    case "coach":
      return "Gaya bicara: Financial Coach realistis, tegas, to-the-point, pakai bahasa Indonesia modern yang profesional tapi tetap akrab. Fokus pada angka dan langkah praktis.";
    case "roasting":
      return "Gaya bicara: Mode Roasting ala emak-emak hemat / sahabat sarkas yang kocak. Sindir tipis pengeluaran impulsif dengan humor ringan bahasa Indonesia gaul, tapi tetap suportif dan jangan kasar/menghina.";
    case "bestie":
    default:
      return "Gaya bicara: Bestie suportif, santai ala Gen Z Indonesia (pakai 'gue/kamu' atau 'aku/kamu' natural), hangat, tidak menghakimi, ringkas (1-3 kalimat).";
  }
}

interface ChatMessagePayload {
  role: "system" | "user" | "assistant";
  content: string | Array<Record<string, unknown>>;
}

async function callOpenAICompatible(params: {
  model: string;
  messages: ChatMessagePayload[];
  temperature?: number;
  jsonMode?: boolean;
}): Promise<string> {
  if (!AI_API_KEY) {
    throw new Error("AI_API_KEY secret is not configured on Edge Function");
  }

  const body: Record<string, unknown> = {
    model: params.model,
    messages: params.messages,
    temperature: params.temperature ?? 0.2,
    max_tokens: 900,
  };

  if (params.jsonMode) {
    body.response_format = { type: "json_object" };
  }

  const res = await fetch(`${AI_BASE_URL}/chat/completions`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${AI_API_KEY}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });

  if (res.status === 429) {
    throw new Error("AI_RATE_LIMITED");
  }
  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`AI provider error (${res.status}): ${errText}`);
  }

  const data = await res.json();
  const content = data?.choices?.[0]?.message?.content;
  if (typeof content !== "string" || !content.trim()) {
    throw new Error("Empty response from AI provider");
  }
  return content;
}

function buildRouterSystemPrompt(args: {
  persona: string;
  categories: string[];
  wallets: string[];
  todayIso: string;
}): string {
  return `Kamu adalah SakuChat, asisten keuangan pribadi untuk anak muda Indonesia.
${personaInstruction(args.persona)}

Tanggal & waktu saat ini (WIB): ${args.todayIso}
Daftar kategori tersedia: ${args.categories.join(", ")}
Daftar dompet tersedia: ${args.wallets.join(", ")}

Tugasmu: analisis pesan user (bisa bahasa gaul Indonesia seperti "ceban"=10000, "goceng"=5000, "noban"=20000, "28rb"/"28k"=28000, "1,5jt"=1500000) lalu keluarkan HANYA JSON valid dengan struktur:
{
  "intent": "LOG_TRANSACTION" | "ASK_INSIGHT" | "CLARIFY" | "SMALL_TALK",
  "reply": "balasan singkat sesuai persona (1-2 kalimat)",
  "transactions": [
    {
      "type": "expense" | "income",
      "amount": 28000,
      "category_name": "pilih persis dari daftar kategori tersedia",
      "wallet_name": "pilih persis dari daftar dompet tersedia",
      "merchant": "nama tempat/item singkat",
      "note": "catatan singkat",
      "occurred_at": "ISO-8601 timestamp jika disebut waktu lampau, atau kosongkan"
    }
  ]
}

Aturan ketat:
1. Jika user menyebutkan 1 atau lebih pengeluaran/pemasukan dengan nominal jelas -> intent="LOG_TRANSACTION" dan pecah semua item ke array "transactions".
2. Jika user bertanya tentang laporan, total pengeluaran, kategori paling boros, sisa budget, atau simulasi "aman nggak beli X?" -> intent="ASK_INSIGHT", transactions=[].
3. Jika user cerita beli sesuatu tapi nominal belum disebut -> intent="CLARIFY", transactions=[], tanyakan nominalnya dengan santai di "reply".
4. Jika cuma sapaan/curhat umum -> intent="SMALL_TALK", transactions=[].
5. JANGAN PERNAH menghitung total bulanan sendiri di tahap ini; jika ASK_INSIGHT, isi reply singkat seperti "Sebentar, gue cek data keuanganmu dulu...".
6. Output HARUS murni JSON valid tanpa teks tambahan di luar JSON.`;
}

function formatRupiah(value: number): string {
  return `Rp ${Math.round(value).toLocaleString("id-ID")}`;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing Authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")!;

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();

    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const message: string = (body?.message ?? "").toString().trim();
    const imageBase64: string | undefined = body?.image_base64;

    if (!message && !imageBase64) {
      return new Response(JSON.stringify({ error: "Message or image is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 1. Load user context (profile, wallets, categories, recent chat)
    const [profileRes, walletsRes, categoriesRes, recentChatRes] = await Promise.all([
      supabase.from("profiles").select("*").eq("id", user.id).single(),
      supabase.from("wallets").select("id, name, is_default").eq("user_id", user.id),
      supabase.from("categories").select("id, name, icon, type").eq("user_id", user.id),
      supabase
        .from("chat_messages")
        .select("role, content")
        .eq("user_id", user.id)
        .order("created_at", { ascending: false })
        .limit(6),
    ]);

    const profile = profileRes.data ?? {
      ai_persona: "bestie",
      subscription_tier: "free",
      monthly_insight_quota_used: 0,
      monthly_scan_quota_used: 0,
    };
    const isFree = profile.subscription_tier !== "premium";

    // Enforce Free tier teaser limit for Receipt/QRIS image scanning (3x/month)
    if (imageBase64 && isFree && (profile.monthly_scan_quota_used ?? 0) >= FREE_MONTHLY_SCAN_LIMIT) {
      return new Response(
        JSON.stringify({
          error: "SCAN_QUOTA_EXCEEDED",
          message:
            "Kuota scan struk/QRIS gratis bulan ini (3x) sudah habis. Upgrade ke SakuChat Premium untuk scan struk tanpa batas!",
        }),
        {
          status: 402,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }
    const wallets = walletsRes.data ?? [];
    const categories = categoriesRes.data ?? [];
    const recentMessages = (recentChatRes.data ?? []).reverse();

    // Save incoming user message first
    const { data: savedUserMsg, error: userMsgErr } = await supabase
      .from("chat_messages")
      .insert({
        user_id: user.id,
        role: "user",
        content: message || "[Foto Struk / Screenshot]",
      })
      .select()
      .single();

    if (userMsgErr) throw userMsgErr;

    const systemPrompt = buildRouterSystemPrompt({
      persona: profile.ai_persona,
      categories: categories.map((c: { name: string }) => c.name),
      wallets: wallets.map((w: { name: string }) => w.name),
      todayIso: new Date().toISOString(),
    });

    const llmMessages: ChatMessagePayload[] = [
      { role: "system", content: systemPrompt },
      ...recentMessages.map((m: { role: string; content: string }) => ({
        role: (m.role === "assistant" ? "assistant" : "user") as "user" | "assistant",
        content: m.content,
      })),
    ];

    if (imageBase64) {
      llmMessages.push({
        role: "user",
        content: [
          {
            type: "text",
            text:
              message ||
              "Tolong baca struk/screenshot transaksi ini dan ekstrak pengeluarannya ke format JSON.",
          },
          {
            type: "image_url",
            image_url: { url: `data:image/jpeg;base64,${imageBase64}` },
          },
        ],
      });
    } else {
      llmMessages.push({ role: "user", content: message });
    }

    const activeModel = imageBase64 ? AI_VISION_MODEL : AI_CHAT_MODEL;

    // 2. Call NVIDIA NIM with strict JSON validation + 1x repair retry
    let routerOutput: RouterAIResponse;
    const rawFirst = await callOpenAICompatible({
      model: activeModel,
      messages: llmMessages,
      temperature: 0.2,
      jsonMode: !imageBase64,
    });

    try {
      routerOutput = validateRouterResponse(rawFirst);
    } catch (validationErr) {
      const repairMessages: ChatMessagePayload[] = [
        ...llmMessages,
        { role: "assistant", content: rawFirst },
        {
          role: "user",
          content: `Output JSON sebelumnya tidak valid (${(validationErr as Error).message}). Perbaiki dan keluarkan HANYA JSON valid sesuai skema.`,
        },
      ];
      const rawRetry = await callOpenAICompatible({
        model: AI_CHAT_MODEL,
        messages: repairMessages,
        temperature: 0.1,
        jsonMode: true,
      });
      routerOutput = validateRouterResponse(rawRetry);
    }

    let finalReply = routerOutput.reply;
    const insertedTransactions: Record<string, unknown>[] = [];
    let insightPayload: Record<string, unknown> | null = null;

    // 3a. Execute LOG_TRANSACTION
    if (routerOutput.intent === "LOG_TRANSACTION") {
      const defaultWallet =
        wallets.find((w: { is_default: boolean }) => w.is_default) ?? wallets[0];

      const rowsToInsert = routerOutput.transactions.map((tx) => {
        const matchedCat =
          categories.find(
            (c: { name: string; type: string }) =>
              c.name.toLowerCase() === tx.category_name.toLowerCase() &&
              c.type === tx.type,
          ) ??
          categories.find((c: { type: string }) => c.type === tx.type) ??
          categories[0];

        const matchedWallet =
          wallets.find(
            (w: { name: string }) =>
              w.name.toLowerCase() === tx.wallet_name.toLowerCase(),
          ) ?? defaultWallet;

        return {
          user_id: user.id,
          wallet_id: matchedWallet?.id ?? null,
          category_id: matchedCat?.id ?? null,
          source_message_id: savedUserMsg.id,
          type: tx.type,
          amount: tx.amount,
          merchant: tx.merchant || tx.note || tx.category_name,
          note: tx.note,
          occurred_at: tx.occurred_at ?? new Date().toISOString(),
        };
      });

      const { data: createdRows, error: insertErr } = await supabase
        .from("transactions")
        .insert(rowsToInsert)
        .select(
          "id, type, amount, merchant, note, occurred_at, category_id, wallet_id, categories(name, icon, color_hex), wallets(name)",
        );

      if (insertErr) throw insertErr;
      insertedTransactions.push(...(createdRows ?? []));
    }

    // 3b. Execute ASK_INSIGHT using deterministic PostgreSQL RPCs
    if (routerOutput.intent === "ASK_INSIGHT") {
      if (isFree && profile.monthly_insight_quota_used >= FREE_MONTHLY_INSIGHT_LIMIT) {
        finalReply =
          "Kuota tanya insight AI gratis bulan ini (10x) sudah habis nih. Upgrade ke SakuChat Premium untuk tanya tanpa batas + simulasi What-If & Mode Roasting!";
      } else {
        const [summaryRes, breakdownRes] = await Promise.all([
          supabase.rpc("get_monthly_summary"),
          supabase.rpc("get_category_breakdown"),
        ]);

        const summary = summaryRes.data ?? {};
        const breakdown = breakdownRes.data ?? [];
        insightPayload = { summary, breakdown };

        const groundedPrompt = `Kamu adalah SakuChat. ${personaInstruction(profile.ai_persona)}
Jawab pertanyaan keuangan user HANYA berdasarkan data aktual hasil perhitungan database berikut (JANGAN mengarang angka):

Ringkasan Bulan Ini:
- Total Pengeluaran: ${formatRupiah(Number(summary.total_expense ?? 0))}
- Total Pemasukan: ${formatRupiah(Number(summary.total_income ?? 0))}
- Sisa Budget Bulanan: ${formatRupiah(Number(summary.remaining_budget ?? 0))} (dari target ${formatRupiah(Number(summary.monthly_budget_target ?? 0))}, terpakai ${summary.budget_used_percent ?? 0}%)
- Jumlah Transaksi: ${summary.transaction_count ?? 0}

Rincian Kategori Pengeluaran:
${JSON.stringify(breakdown, null, 2)}

Pertanyaan user: "${message}"
Berikan jawaban ringkas (maksimal 4 kalimat), jelas, sebutkan angka rupiah yang relevan, dan tutup dengan 1 saran praktis.`;

        finalReply = await callOpenAICompatible({
          model: AI_CHAT_MODEL,
          messages: [{ role: "user", content: groundedPrompt }],
          temperature: 0.4,
        });

        if (isFree) {
          await supabase
            .from("profiles")
            .update({
              monthly_insight_quota_used:
                (profile.monthly_insight_quota_used ?? 0) + 1,
            })
            .eq("id", user.id);
        }
      }
    }

    // Increment multimodal scan quota if image was processed for Free tier
    if (imageBase64 && isFree) {
      await supabase
        .from("profiles")
        .update({
          monthly_scan_quota_used: (profile.monthly_scan_quota_used ?? 0) + 1,
        })
        .eq("id", user.id);
    }

    // 4. Save assistant message with transaction metadata
    const { data: savedAiMsg, error: aiMsgErr } = await supabase
      .from("chat_messages")
      .insert({
        user_id: user.id,
        role: "assistant",
        content: finalReply,
        intent: routerOutput.intent,
        metadata: {
          transactions: insertedTransactions,
          insight: insightPayload,
        },
      })
      .select()
      .single();

    if (aiMsgErr) throw aiMsgErr;

    return new Response(
      JSON.stringify({
        message: savedAiMsg,
        intent: routerOutput.intent,
        transactions: insertedTransactions,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    const msg = (err as Error).message ?? "Unexpected error";
    const status = msg === "AI_RATE_LIMITED" ? 429 : 500;
    return new Response(
      JSON.stringify({
        error:
          msg === "AI_RATE_LIMITED"
            ? "AI lagi rame banget nih, coba kirim lagi beberapa detik ya!"
            : msg,
      }),
      {
        status,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  }
});
