// extract: turns a spoken brain dump into people cards.
// The app sends { text }. This function reads the user's existing people
// (that is Claude's memory of them), asks Claude to sort the dump, and
// returns proposals. Nothing is saved here: the user reviews and saves in the app.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { callClaude, cors, json } from "../_shared/claude.ts";

const SLICES = ["family", "childhood", "friends", "love", "mentors", "colleagues", "builders", "industry"];
const FESTIVALS = [
  "new_year", "christmas", "easter", "thanksgiving", "diwali", "holi", "pongal",
  "onam", "eid_al_fitr", "eid_al_adha", "lunar_new_year", "hanukkah",
];

const TOOL = {
  name: "save_people",
  description: "Save every real person mentioned in the brain dump.",
  input_schema: {
    type: "object",
    properties: {
      people: {
        type: "array",
        items: {
          type: "object",
          properties: {
            name: { type: "string", description: "Full name as best known." },
            match_id: {
              type: ["string", "null"],
              description: "id of the existing person if this is the same person, else null.",
            },
            slice: { type: "string", enum: SLICES },
            ring: {
              type: "integer", minimum: 0, maximum: 3,
              description: "0 inner circle (talk naturally, e.g. best friends who call on their own), 1 monthly, 2 quarterly, 3 yearly",
            },
            city: { type: "string", description: "Where they live now, else where the user knew them. Empty if unknown." },
            lat: { type: ["number", "null"], description: "Latitude of that city, or null if city is empty." },
            lng: { type: ["number", "null"], description: "Longitude of that city, or null if city is empty." },
            needs: { type: "string", description: "What they are looking for or struggling with, if the user said. Else empty." },
            roles: {
              type: "array",
              description: "Roles they play for the user, only what the speech says. e.g. a restaurant manager is connector, a classmate is peer.",
              items: { type: "string", enum: ["mentor", "investor", "doctor", "pet", "industry", "founder", "lawyer", "politics", "media", "connector", "peer"] },
            },
            chance: {
              type: "string",
              description: "A health, wealth or children moment where the user could help, if the user said one. Else empty.",
            },
            relation: { type: "string", description: "Short role, e.g. 'CEO of a consulting firm'." },
            story: { type: "string", description: "1 to 2 short clean sentences in third person. The input is raw speech: drop fillers (uh, um, like) and when the user corrects themselves (\"Gautam, sorry, Surya\") keep only the correction. Never copy the speech as it is. Never invent facts." },
            to_tell: { type: "string", description: "What the user wants to tell them, or empty." },
            give: { type: "string", description: "One concrete give-first idea, or empty." },
            birthday: { type: ["string", "null"], description: "MM-DD or YYYY-MM-DD only if the user said it." },
            celebrates: {
              type: "array",
              items: { type: "string", enum: FESTIVALS },
              description: "Only festivals the user explicitly said this person celebrates. Never guess from name or ethnicity.",
            },
            met_today: { type: "boolean", description: "True if the user met or talked to them in this dump." },
            lost: { type: "boolean", description: "True only if the user says they lost touch." },
          },
          required: ["name", "match_id", "slice", "ring", "city", "lat", "lng", "needs", "chance", "relation", "story", "to_tell", "give", "birthday", "celebrates", "met_today", "lost"],
        },
      },
    },
    required: ["people"],
  },
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const { text } = await req.json();
    if (!text || typeof text !== "string" || !text.trim()) return json({ error: "Empty dump." }, 400);
    if (text.length > 40000) return json({ error: "That dump is too long. Split it in two." }, 400);

    // Act as the signed-in user, so Row Level Security only shows their people.
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization")! } } },
    );
    const { data: people, error } = await supabase
      .from("people")
      .select("id,name,relation,slice,city")
      .order("name")
      .limit(1000);
    if (error) return json({ error: error.message }, 401);

    const known = (people ?? [])
      .map((p) => `${p.id} | ${p.name} | ${p.relation} | ${p.slice} | ${p.city}`)
      .join("\n");

    const { toolInput } = await callClaude({
      model: Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
      maxTokens: 4000,
      tool: TOOL,
      system:
        "You sort a person's spoken brain dump into a relationship map. Speech-to-text makes spelling mistakes, " +
        "so match names to existing people when it is clearly the same person. " +
        "Personal slices: family, childhood (neighbors, school friends, school teachers), friends, love. " +
        "Professional slices: mentors (people who guide them), colleagues (bosses, coworkers), " +
        "builders (cofounders, founders, startup and classmate peers), industry (people in fields they target). " +
        "Rings follow Never Eat Alone: 0 inner circle (closest people they talk to naturally), 1 ping monthly " +
        "(mentors and people they are actively building with), 2 quarterly, 3 yearly (acquaintances, just met). " +
        "Use only what the user said. Never invent details, religion, or ethnicity. Skip celebrities only name-dropped. " +
        "City is where they live or work now, never their hometown (put a hometown in relation). Write story, to_tell, give and needs as short clean notes, never the raw speech.",
      user: `Existing people (id | name | relation | slice | city):\n${known || "none yet"}\n\nBRAIN DUMP:\n${text}`,
    });

    const result = (toolInput as { people?: unknown[] })?.people ?? [];
    return json({ people: result });
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});
