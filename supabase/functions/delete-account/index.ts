// delete-account: permanently deletes the signed-in user and all their data.
// Apple and Google both require an in-app way to delete an account.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { cors, json } from "../_shared/claude.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const asUser = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization")! } },
    });
    const { data: { user }, error } = await asUser.auth.getUser();
    if (error || !user) return json({ error: "Not signed in." }, 401);

    // Admin client: only exists on the server. Deleting the auth user
    // cascades to people, interactions and dumps.
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { error: delErr } = await admin.auth.admin.deleteUser(user.id);
    if (delErr) return json({ error: delErr.message }, 500);

    return json({ deleted: true });
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});
