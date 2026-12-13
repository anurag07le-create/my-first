-- ============================================================================
-- patch-027: Shop Manager access + Open/Closed challans (run AFTER patch-026)
--
--   1) shop data tables  -> admin | shop | shop_manager may read & write
--   2) shop_settings     -> all three may READ (the challan header is needed to
--                           print any challan); only admin | shop may WRITE
--   3) storage buckets   -> raw-photos & lot-photos include shop_manager
--   4) a Factory challan now stays OPEN until its factory lot is completed
--      (lots.closed_at); a trigger then auto-closes the shop challan.
-- ============================================================================

-- 1) shop data tables: add shop_manager ------------------------------------
do $$
declare t text;
begin
  foreach t in array array['fabric_types','raw_jobbers','raw_inward','raw_lots',
                            'raw_challan','raw_challan_line']
  loop
    execute format('drop policy if exists p_%s_shop on public.%I', t, t);
    execute format(
      'create policy p_%s_shop on public.%I for all '
      'using (is_admin() or user_has_role(''shop'') or user_has_role(''shop_manager'')) '
      'with check (is_admin() or user_has_role(''shop'') or user_has_role(''shop_manager''))',
      t, t);
  end loop;
end $$;

-- 2) shop_settings: read for any shop-side user, write for Shop admin only --
drop policy if exists p_shop_settings_shop  on public.shop_settings;
drop policy if exists p_shop_settings_read  on public.shop_settings;
drop policy if exists p_shop_settings_write on public.shop_settings;
create policy p_shop_settings_read on public.shop_settings for select
  using (is_admin() or user_has_role('shop') or user_has_role('shop_manager'));
create policy p_shop_settings_write on public.shop_settings for all
  using (is_admin() or user_has_role('shop'))
  with check (is_admin() or user_has_role('shop'));

-- 3) storage: raw-material + lot photos include shop_manager ---------------
drop policy if exists s_shop_raw on storage.objects;
create policy s_shop_raw on storage.objects for all
  using (bucket_id = 'raw-photos' and (is_admin() or user_has_role('shop') or user_has_role('shop_manager')))
  with check (bucket_id = 'raw-photos' and (is_admin() or user_has_role('shop') or user_has_role('shop_manager')));

drop policy if exists s_shop_lot on storage.objects;
create policy s_shop_lot on storage.objects for all
  using (bucket_id = 'lot-photos' and (is_admin() or user_has_role('shop') or user_has_role('shop_manager')))
  with check (bucket_id = 'lot-photos' and (is_admin() or user_has_role('shop') or user_has_role('shop_manager')));

-- 4) when a factory lot is completed, auto-close the shop challan ----------
create or replace function public.close_raw_challan_on_lot_close()
  returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.closed_at is not null and old.closed_at is null then
    update public.raw_challan set closed = true where lot_id = new.id;
  end if;
  return new;
end $$;

drop trigger if exists trg_close_raw_challan on public.lots;
create trigger trg_close_raw_challan
  after update of closed_at on public.lots
  for each row execute function public.close_raw_challan_on_lot_close();

-- end of patch-027
