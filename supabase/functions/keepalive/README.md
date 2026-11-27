# keepalive — Supabase project keep-alive

Supabase pauses free-tier projects after ~7 days of inactivity. This keeps the
project active with no manual work.

## What is already live (no action needed)

`supabase/patch-011.sql` has been applied to the database. It created:

- **`public.demo_heartbeat`** — a tiny table that logs each keep-alive write.
- **`public.demo_heartbeat_tick()`** — inserts one heartbeat row.
- A **pg_cron** job `demo-heartbeat` running `0 6 */4 * *` (06:00 UTC every 4th
  day — the longest gap stays under 7 days). This writes to the database on a
  schedule by itself, so the project stays active.

Check it anytime:
```sql
select * from cron.job where jobname = 'demo-heartbeat';
select * from public.demo_heartbeat order by created_at desc limit 5;
```

## This edge function (optional HTTP keep-alive)

An HTTP request to the project is the strongest signal of activity. Deploy this
function and (optionally) have the cron call it over HTTP as a belt-and-braces
layer.

1. Deploy (needs the Supabase CLI, logged in once with `supabase login`):
   ```bash
   supabase functions deploy keepalive --project-ref idbqhzvezfqzgiusfrdl
   ```
2. Test:
   ```bash
   curl -X POST https://idbqhzvezfqzgiusfrdl.supabase.co/functions/v1/keepalive \
        -H "Authorization: Bearer <YOUR_PUBLISHABLE_KEY>"
   ```
3. (Optional) Schedule the HTTP call from the database with pg_cron + pg_net:
   ```sql
   create extension if not exists pg_net;
   select cron.schedule('demo-heartbeat-http', '30 6 */4 * *', $$
     select net.http_post(
       url := 'https://idbqhzvezfqzgiusfrdl.supabase.co/functions/v1/keepalive',
       headers := '{"Authorization":"Bearer <YOUR_PUBLISHABLE_KEY>","Content-Type":"application/json"}'::jsonb
     );
   $$);
   ```

The service role key is injected by the platform at runtime; never put it in
this repo.
