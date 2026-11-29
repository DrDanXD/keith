// locate: puts people on the Earth.
// Finds the signed-in user's people who have a city but no coordinates,
// asks Claude for each city's latitude and longitude, and saves them.
// Returns { updated }.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { callClaude, cors, json } from "../_shared/claude.ts";

const TOOL = {
  name: "save_coordinates",
  description: "Save the latitude and longitude of each city.",
  input_schema: {
    type: "object",
    properties: {
      cities: {
        type: "array",
        items: {
          type: "object",
          properties: {
            city: { type: "string", description: "Exactly as given." },
            lat: { type: ["number", "null"] },
            lng: { type: ["number", "null"] },
          },
          required: ["city", "lat", "lng"],
        },
      },
    },
    required: ["cities"],
  },
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const body = await req.json().catch(() => ({}));
    // { city } alone: just look up one place (used for your home city). Saves nothing.
    if (typeof body?.city === "string" && body.city.trim()) {
      const { toolInput } = await callClaude({
        model: Deno.env.get("CLAUDE_FAST_MODEL") ?? Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
        maxTokens: 300,
        tool: TOOL,
        system: "Give the latitude and longitude of the center of the place. Null if too vague.",
        user: body.city.trim(),
      });
      const c = (toolInput as { cities?: { lat: number | null; lng: number | null }[] })?.cities?.[0];
      return json({ lat: c?.lat ?? null, lng: c?.lng ?? null });
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization")! } } },
    );
    const { data: people, error } = await supabase
      .from("people")
      .select("id,city")
      .neq("city", "")
      .is("lat", null)
      .limit(500);
    if (error) return json({ error: error.message }, 401);
    if (!people?.length) return json({ updated: 0 });

    const cities = [...new Set(people.map((p) => p.city.trim()).filter(Boolean))];
    const { toolInput } = await callClaude({
      model: Deno.env.get("CLAUDE_FAST_MODEL") ?? Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
      maxTokens: 4000,
      tool: TOOL,
      system:
        "Give the latitude and longitude of the center of each place. Places can be cities, campuses, " +
        "companies with a known HQ city, or regions. If a place is too vague to place, return null for both.",
      user: cities.join("\n"),
    });

    const found = new Map<string, { lat: number | null; lng: number | null }>();
    for (const c of ((toolInput as { cities?: { city: string; lat: number | null; lng: number | null }[] })?.cities ?? [])) {
      found.set(c.city.trim().toLowerCase(), { lat: c.lat, lng: c.lng });
    }

    let updated = 0;
    for (const p of people) {
      const hit = found.get(p.city.trim().toLowerCase());
      if (!hit || hit.lat == null || hit.lng == null) continue;
      // A tiny random nudge so people in the same city do not sit on one pixel.
      const lat = hit.lat + (Math.random() - 0.5) * 0.08;
      const lng = hit.lng + (Math.random() - 0.5) * 0.08;
      const { error: e } = await supabase.from("people").update({ lat, lng }).eq("id", p.id);
      if (!e) updated++;
    }
    return json({ updated });
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});
