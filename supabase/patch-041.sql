-- patch-041: enable Realtime for outside_work (handwork challans)
--
-- The standalone Handwork screen subscribes to live changes on outside_work
-- (like every other list in the app). The table was created in patch-039 but
-- never added to the `supabase_realtime` publication, so the subscription
-- failed with "Unable to subscribe to changes ... check Realtime is enabled".
--
-- Idempotent — safe to run more than once.

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'outside_work'
  ) then
    alter publication supabase_realtime add table outside_work;
  end if;
end $$;
