// Shared helpers for talking to the Claude API from Supabase Edge Functions.
// The API key lives only here on the server (as a secret), never in the app.

export const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

type ClaudeTool = { name: string; description: string; input_schema: Record<string, unknown> };

export async function callClaude(opts: {
  model: string;
  system: string;
  user: string;
  messages?: { role: "user" | "assistant"; content: string }[]; // when set, replaces `user` (multi-turn chat)
  maxTokens?: number;
  tool?: ClaudeTool; // when set, Claude must answer by calling this tool (reliable JSON)
}): Promise<{ text: string; toolInput: unknown }> {
  const key = Deno.env.get("ANTHROPIC_API_KEY");
  if (!key) throw new Error("ANTHROPIC_API_KEY secret is not set");

  const body: Record<string, unknown> = {
    model: opts.model,
    max_tokens: opts.maxTokens ?? 2000,
    system: opts.system,
    messages: opts.messages?.length ? opts.messages : [{ role: "user", content: opts.user }],
  };
  if (opts.tool) {
    body.tools = [opts.tool];
    body.tool_choice = { type: "tool", name: opts.tool.name };
  }

  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": key,
      "anthropic-version": "2023-06-01",
      "content-type": "application/json",
    },
    body: JSON.stringify(body),
  });

  if (!res.ok) {
    const detail = await res.text();
    throw new Error(`Claude API ${res.status}: ${detail.slice(0, 400)}`);
  }

  const data = await res.json();
  let text = "";
  let toolInput: unknown = null;
  for (const block of data.content ?? []) {
    if (block.type === "text") text += block.text;
    if (block.type === "tool_use") toolInput = block.input;
  }
  return { text: text.trim(), toolInput };
}
