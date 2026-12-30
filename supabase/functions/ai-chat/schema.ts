// Strict validation for AI JSON responses (no external deps needed in Deno)

export type IntentType =
  | "LOG_TRANSACTION"
  | "ASK_INSIGHT"
  | "CLARIFY"
  | "SMALL_TALK";

export interface ParsedTransactionItem {
  type: "expense" | "income";
  amount: number;
  category_name: string;
  wallet_name: string;
  merchant: string;
  note: string;
  occurred_at?: string;
}

export interface RouterAIResponse {
  intent: IntentType;
  reply: string;
  transactions: ParsedTransactionItem[];
}

export function extractJsonBlock(raw: string): string {
  const trimmed = raw.trim();
  const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  if (fenced && fenced[1]) return fenced[1].trim();

  const firstBrace = trimmed.indexOf("{");
  const lastBrace = trimmed.lastIndexOf("}");
  if (firstBrace !== -1 && lastBrace > firstBrace) {
    return trimmed.slice(firstBrace, lastBrace + 1);
  }
  return trimmed;
}

export function validateRouterResponse(raw: string): RouterAIResponse {
  const jsonText = extractJsonBlock(raw);
  const parsed = JSON.parse(jsonText);

  const validIntents: IntentType[] = [
    "LOG_TRANSACTION",
    "ASK_INSIGHT",
    "CLARIFY",
    "SMALL_TALK",
  ];
  if (!parsed || typeof parsed !== "object") {
    throw new Error("Response is not a JSON object");
  }
  if (!validIntents.includes(parsed.intent)) {
    throw new Error(`Invalid intent: ${String(parsed.intent)}`);
  }
  if (typeof parsed.reply !== "string" || parsed.reply.trim().length === 0) {
    throw new Error("Missing non-empty reply string");
  }

  const rawItems = Array.isArray(parsed.transactions) ? parsed.transactions : [];
  const transactions: ParsedTransactionItem[] = [];

  for (const item of rawItems) {
    if (!item || typeof item !== "object") continue;
    const type = item.type === "income" ? "income" : "expense";
    const amount = Number(item.amount);
    if (!Number.isFinite(amount) || amount <= 0) {
      throw new Error(`Invalid transaction amount: ${String(item.amount)}`);
    }

    transactions.push({
      type,
      amount: Math.round(amount),
      category_name:
        typeof item.category_name === "string" && item.category_name.trim()
          ? item.category_name.trim()
          : type === "income"
          ? "Gaji"
          : "Lainnya",
      wallet_name:
        typeof item.wallet_name === "string" && item.wallet_name.trim()
          ? item.wallet_name.trim()
          : "BCA",
      merchant:
        typeof item.merchant === "string" ? item.merchant.trim() : "",
      note: typeof item.note === "string" ? item.note.trim() : "",
      occurred_at:
        typeof item.occurred_at === "string" && !Number.isNaN(Date.parse(item.occurred_at))
          ? item.occurred_at
          : undefined,
    });
  }

  if (parsed.intent === "LOG_TRANSACTION" && transactions.length === 0) {
    throw new Error("LOG_TRANSACTION intent returned empty transactions array");
  }

  return {
    intent: parsed.intent,
    reply: parsed.reply.trim(),
    transactions,
  };
}
