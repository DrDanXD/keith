// draft: writes one short message to a person, in the user's voice.
// The app sends { person, kind?, occasion?, aboutMe?, other? }.
// kind:
//   ping      a light hello (default)
//   occasion  a birthday or festival wish
//   followup  the 12 to 24 hour thank-you after meeting someone (ch. 13)
//   update    a life update for a mentor, no ask (ch. 2 Don't keep score, ch. 29 mentors)
//   intro     introduce `person` to `other` because one can help the other (ch. 19 social arbitrage)

import { callClaude, cors, json } from "../_shared/claude.ts";

type P = { name: string; relation?: string; story?: string; to_tell?: string; give?: string; needs?: string; last_contact?: string };

const describe = (p: P) =>
  [
    `Name: ${p.name}`,
    `Who they are: ${p.relation || "unknown"}`,
    `Our story: ${p.story || "not recorded"}`,
    p.to_tell ? `What I want to tell them: ${p.to_tell}` : "",
    p.give ? `Give-first idea: ${p.give}` : "",
    p.needs ? `What they are looking for: ${p.needs}` : "",
    `Last contact: ${p.last_contact || "long ago or never"}`,
  ].filter(Boolean).join("\n");

const GOALS: Record<string, string> = {
  ping: "A light, warm hello. Mention one shared detail. Ask nothing except maybe a quick call.",
  occasion: "A warm wish for the occasion. Personal, not generic. No ask.",
  followup:
    "A thank-you sent within a day of meeting. Name one specific thing from the meeting. " +
    "Offer something useful back. Suggest one simple next step.",
  update:
    "A short life update to someone who helped the user. Thank them for a specific thing they did. " +
    "Share what the user is doing now. Absolutely no ask. This builds a genuine relationship, not a transaction.",
  intro:
    "An introduction message the user can send to the first person, offering to connect them with the second person " +
    "because one can help the other. Explain in one line why they should meet. Ask if they are open to it first.",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const { person, kind, occasion, aboutMe, other } = await req.json();
    if (!person?.name) return json({ error: "Missing person." }, 400);
    const k: string = kind || (occasion ? "occasion" : "ping");
    return await write(person, k, occasion, aboutMe, other);
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});

async function write(person: P, kind: string, occasion?: string, aboutMe?: string, other?: P) {
  const goal = GOALS[kind] ?? GOALS.ping;
  const { text } = await callClaude({
    model: Deno.env.get("CLAUDE_FAST_MODEL") ?? Deno.env.get("CLAUDE_MODEL") ?? "claude-sonnet-5-5",
    maxTokens: 350,
    system:
      "Write one short WhatsApp message from the user to someone in their network. " +
      "Follow Never Eat Alone: lead with them, give before asking, never keep score. " +
      "Use one specific shared detail if there is one. Respectful to teachers and elders. " +
      "Voice: warm, casual, short direct sentences, very few commas, no em dashes, no hyphens. " +
      "2 to 4 sentences. Reply with only the message.\n\nThis message: " + goal,
    user: [
      `TO\n${describe(person)}`,
      kind === "intro" && other ? `\nTHE PERSON TO INTRODUCE THEM TO\n${describe(other)}` : "",
      occasion ? `\nOccasion: ${occasion}` : "",
      aboutMe ? `\nWhat I am up to right now: ${aboutMe}` : "",
    ].filter(Boolean).join("\n"),
  });
  return json({ text });
}
