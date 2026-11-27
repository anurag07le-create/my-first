-- Keep-alive: a tiny table + a scheduled write so the free-tier Supabase
-- project stays active (Supabase pauses projects idle for ~7 days).
create table if not exists public.demo_heartbeat (
  id         uuid primary key default gen_random_uuid(),
  note       text not null default 'keep-alive',
  source     text not null default 'cron',
  created_at timestamptz not null default now()
);
alter table public.demo_heartbeat enable row level security;

-- Only an admin can read it; the writer (cron / service role) bypasses RLS.
drop policy if exists p_heartbeat_admin on public.demo_heartbeat;
create policy p_heartbeat_admin on public.demo_heartbeat
  for select using (is_admin());

-- The function the cron job (and the edge function) call to log a heartbeat.
create or replace function public.demo_heartbeat_tick(p_source text default 'cron')
returns void language sql security definer set search_path = public as $$
  insert into public.demo_heartbeat(note, source) values ('keep-alive', coalesce(p_source, 'cron'));
$$;

-- Schedule it every 4th day at 06:00 UTC (longest gap < 7 days).
create extension if not exists pg_cron;
select cron.schedule('demo-heartbeat', '0 6 */4 * *', $$ select public.demo_heartbeat_tick('cron') $$);

-- Prove it works right now with one immediate tick.
select public.demo_heartbeat_tick('setup');
