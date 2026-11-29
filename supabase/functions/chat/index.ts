// chat: "Ask Butterflies". Claude answers questions about your own network.
// Body: { messages: [{ role: "user" | "assistant", content: string }] }
// Returns { text }. Saves nothing.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { callClaude, cors, json } from "../_shared/claude.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const { messages } = await req.json();
    if (!Array.isArray(messages) || !messages.length) return json({ error: "No question" }, 400);
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization")! } } },
    );
    const [{ data: people, error }, { data: goals }] = await Promise.all([
      supabase.from("people")
        .select("name,slice,ring,roles,relation,city,story,needs,give,last_contact")
        .eq("lost", false).limit(600),
      supabase.from("goals").select("horizon,text").eq("done", false),
    ]);
    if (error) return json({ error: error.message }, 401);

    const list = (people ?? []).map((p) =>
      [p.name, p.slice, `ring ${p.ring}`, (p.roles ?? []).join("/"), p.relation, p.city, (p.story ?? "").slice(0, 160),
        p.needs && `needs: ${p.needs}`, p.give && `can give: ${p.give}`, `last talked: ${p.last_contact ?? "never"}`]
        .filter(Boolean).join(" | ")
    ).join("\n");

    const system =
      `You are Butterflies, a warm, sharp assistant for one person's own network, built on Keith Ferrazzi's Never Eat Alone. ` +
      `Answer only from the list. Never invent people or facts. Use names exactly as listed. ` +
      `Short plain sentences, no em dashes, no markdown headers, under 120 words unless asked for more. ` +
      `Lead with generosity: suggest what the user can give before what they can ask.\n\n` +
      `TODAY: ${new Date().toISOString().slice(0, 10)}\n` +
      `GOALS: ${(goals ?? []).map((g) => `(${g.horizon}) ${g.text}`).join(" | ") || "-"}\n\n` +
      `PEOPLE (name | circle | ring | roles | relation | city | story | needs | can give | last talked):\n${list}`;

    const clean = messages.slice(-12)
      .filter((m: { role: string; content: string }) => (m.role === "user" || m.role === "assistant") && typeof m.content === "string")
      .map((m: { role: "user" | "assistant"; content: string }) => ({ role: m.role, content: m.content.slice(0, 4000) }));
    while (clean.length && clean[0].role !== "user") clean.shift();
    if (!clean.length) return json({ error: "No question" }, 400);

    const { text } = await callClaude({
      model: Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
      system,
      user: "",
      messages: clean,
      maxTokens: 700,
    });
    return json({ text });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
