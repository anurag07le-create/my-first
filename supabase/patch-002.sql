-- Patch 002: enable realtime on the streamed tables so the app's .stream()
-- subscriptions actually receive live updates (RLS still filters per user).
do $$
declare t text;
begin
  foreach t in array array['lots','lot_lines','lot_groups','workers','patterns','activity_log']
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
