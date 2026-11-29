// suggest: Claude reads your whole network and your goals and finds ways to give.
// Never Eat Alone:
//   ch. 19 social arbitrage   connect two of your people when one can help the other
//   ch. 18 health, wealth, children   moments that build lifelong loyalty
//   ch. 3  Networking Action Plan     who can help with each goal
// Returns { intros: [...], chances: [...], goal_help: [...] }. Saves nothing.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { callClaude, cors, json } from "../_shared/claude.ts";

const TOOL = {
  name: "suggest",
  description: "Suggest generous actions inside the user's network.",
  input_schema: {
    type: "object",
    properties: {
      intros: {
        type: "array",
        description: "Up to 5 introductions where one person can clearly help the other.",
        items: {
          type: "object",
          properties: {
            a_id: { type: "string" },
            b_id: { type: "string" },
            why: { type: "string", description: "One short line in plain words." },
          },
          required: ["a_id", "b_id", "why"],
        },
      },
      chances: {
        type: "array",
        description: "Up to 5 health, wealth or children moments where the user can help someone.",
        items: {
          type: "object",
          properties: {
            person_id: { type: "string" },
            idea: { type: "string", description: "One concrete action, one line." },
          },
          required: ["person_id", "idea"],
        },
      },
      goal_help: {
        type: "array",
        description: "For each goal, the people best placed to help.",
        items: {
          type: "object",
          properties: {
            goal_id: { type: "string" },
            person_ids: { type: "array", items: { type: "string" }, maxItems: 4 },
            why: { type: "string" },
          },
          required: ["goal_id", "person_ids", "why"],
        },
      },
    },
    required: ["intros", "chances", "goal_help"],
  },
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization")! } } },
    );
    const [{ data: people, error }, { data: goals }] = await Promise.all([
      supabase.from("people").select("id,name,slice,relation,city,story,needs,give,chance").eq("lost", false).limit(600),
      supabase.from("goals").select("id,horizon,text").eq("done", false),
    ]);
    if (error) return json({ error: error.message }, 401);
    if (!people?.length) return json({ intros: [], chances: [], goal_help: [] });

    const list = people
      .map((p) =>
        [p.id, p.name, p.slice, p.relation, p.city, p.story, p.needs && `needs: ${p.needs}`, p.give && `can give: ${p.give}`,
          p.chance && `chance: ${p.chance}`].filter(Boolean).join(" | ")
      )
      .join("\n");
    const goalList = (goals ?? []).map((g) => `${g.id} | ${g.horizon} | ${g.text}`).join("\n");

    const { toolInput } = await callClaude({
      model: Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
      maxTokens: 3000,
      tool: TOOL,
      system:
        "You help a person practice Never Eat Alone. Find real, specific ways for them to give. " +
        "Only suggest an intro when the notes clearly show one person needs what the other has. " +
        "Only suggest a chance when the notes mention health, money or kids. Never invent facts. " +
        "Use only ids from the lists. Fewer, better suggestions beat many weak ones. Empty lists are fine.",
      user: `PEOPLE (id | name | slice | relation | city | story | ...):\n${list}\n\nGOALS (id | horizon | text):\n${goalList || "none"}`,
    });
    const out = (toolInput ?? {}) as Record<string, unknown>;
    return json({ intros: out.intros ?? [], chances: out.chances ?? [], goal_help: out.goal_help ?? [] });
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});
