// tag: Claude tags each person with the roles they play for you (the power map).
// Uses only what your notes say. Writes the roles to your own rows. Returns { tagged }.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { callClaude, cors, json } from "../_shared/claude.ts";

const ROLES = ["mentor", "investor", "doctor", "pet", "industry", "founder", "lawyer", "politics", "media", "connector", "peer"];

const TOOL = {
  name: "save_roles",
  description: "Save the roles each person plays for the user.",
  input_schema: {
    type: "object",
    properties: {
      people: {
        type: "array",
        items: {
          type: "object",
          properties: {
            id: { type: "string" },
            roles: { type: "array", items: { type: "string", enum: ROLES } },
          },
          required: ["id", "roles"],
        },
      },
    },
    required: ["people"],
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
    const { data: people, error } = await supabase.from("people").select("id,name,slice,relation,city,story").limit(600);
    if (error) return json({ error: error.message }, 401);
    if (!people?.length) return json({ tagged: 0 });

    const list = people.map((p) => [p.id, p.name, p.slice, p.relation, p.city, (p.story ?? "").slice(0, 160)].join(" | ")).join("\n");
    const { toolInput } = await callClaude({
      model: Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
      system:
        "Tag each person with the roles they play for the user. Use only what the notes say. Never guess. A person can have zero, one or several roles.\n" +
        "mentor: mentors, professors, elders who guide. investor: angels, VCs, people who fund. doctor: doctors, clinicians, medical researchers. " +
        "pet: vets, pet industry. industry: consultants, pharma and healthcare industry people, corporate managers. founder: startup founders and builders. " +
        "lawyer: lawyers, accountants, advisors. politics: politicians, government, policy people. media: journalists, reporters, creators, podcasters. " +
        "connector: restaurateurs, headhunters, fundraisers, PR people, community and event hosts, wealthy or very well connected people. " +
        "peer: students, classmates, roommates, same-age friends.",
      user: `PEOPLE (id | name | circle | relation | city | story):\n${list}`,
      maxTokens: 8000,
      tool: TOOL,
    });

    const rows = ((toolInput as { people?: { id: string; roles: string[] }[] })?.people ?? [])
      .filter((r) => people.some((p) => p.id === r.id));
    let tagged = 0;
    for (const r of rows) {
      const roles = [...new Set((r.roles ?? []).filter((x) => ROLES.includes(x)))];
      const { error: e } = await supabase.from("people").update({ roles }).eq("id", r.id);
      if (!e) tagged++;
    }
    return json({ tagged });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
