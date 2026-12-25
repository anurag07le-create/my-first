-- ============================================================================
-- patch-038: Soft-delete (7-day recoverable) for shop stock inward & challans
--            (run AFTER patch-037)
--
-- Shop managers (and admins) can delete a stock-inward receipt or a shop
-- (outside) challan. Deletes are SOFT: a `deleted_at` stamp hides the row from
-- every list but keeps it recoverable for 7 days, after which a daily purge
-- removes it for good. RLS already lets admin / shop / shop_manager update and
-- delete these tables (patch-027), so no new policy is needed — only the
-- columns, a purge function, and (where pg_cron exists) a daily schedule.
--
-- Soft-deleting an inward also stamps its raw_lots; soft-deleting a challan
-- also stamps its raw_challan_line. That frees the cloth again and keeps stale
-- rows out of balance sums. The app and web filter `deleted_at is null` on
-- every read, and show a "Recently deleted" list for the 7-day window.
-- ============================================================================

alter table public.raw_inward       add column if not exists deleted_at timestamptz;
alter table public.raw_lots         add column if not exists deleted_at timestamptz;
alter table public.raw_challan      add column if not exists deleted_at timestamptz;
alter table public.raw_challan_line add column if not exists deleted_at timestamptz;

-- Purge anything soft-deleted more than 7 days ago. Children cascade via FK
-- (raw_lots -> raw_inward, raw_challan_line -> raw_challan on delete cascade);
-- a challan line that pointed at a purged raw_lot has its raw_lot_id set null.
create or replace function public.purge_deleted_shop()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.raw_inward
    where deleted_at is not null and deleted_at < now() - interval '7 days';
  delete from public.raw_challan
    where deleted_at is not null and deleted_at < now() - interval '7 days';
end;
$$;

-- Run the purge daily at 03:00 UTC — only if pg_cron is installed and the job
-- is not already scheduled. If pg_cron is absent, rows simply stay hidden past
-- 7 days (never shown, never restorable); purge_deleted_shop() can be run by
-- hand or wired to a scheduler later.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron')
     and not exists (select 1 from cron.job where jobname = 'purge-deleted-shop') then
    perform cron.schedule('purge-deleted-shop', '0 3 * * *', 'select public.purge_deleted_shop()');
  end if;
end $$;

-- end of patch-038
