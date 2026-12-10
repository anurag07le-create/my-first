-- ============================================================================
-- patch-022: add the shop + expenses tables to the realtime publication so the
-- app's live lists (.stream()) actually emit rows. Without this, fabric types,
-- jobbers and expenses never show up in the app (empty dropdowns/lists), which
-- also blocks building a challan.
-- ============================================================================
do $$
declare t text;
begin
  foreach t in array array['fabric_types','raw_jobbers','raw_inward','raw_lots',
                            'raw_challan','raw_challan_line','shop_settings','expenses']
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- end of patch-022
