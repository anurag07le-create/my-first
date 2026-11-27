// Supabase Edge Function: keepalive
// Writes one row into public.demo_heartbeat so the free-tier project registers
// activity and does not get paused (Supabase pauses projects idle for ~7 days).
//
// Deploy (one time):
//   supabase functions deploy keepalive --project-ref idbqhzvezfqzgiusfrdl
// Test:
//   curl -X POST https://idbqhzvezfqzgiusfrdl.supabase.co/functions/v1/keepalive \
//        -H "Authorization: Bearer <YOUR_ANON_OR_PUBLISHABLE_KEY>"
//
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are injected automatically by the
// platform — no secrets live in this file or the repo.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";

Deno.serve(async () => {
  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const { error } = await supabase
      .from("demo_heartbeat")
      .insert({ note: "keep-alive", source: "edge" });
    if (error) throw error;
    return Response.json({ ok: true, at: new Date().toISOString() });
  } catch (e) {
    return Response.json({ ok: false, error: String(e) }, { status: 500 });
  }
});
