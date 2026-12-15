-- ============================================================================
-- patch-031: let a worker see their OWN pay amounts.
--
-- worker_private (which holds per-worker rate overrides) is admin-only, so the
-- worker app could only show piece counts, not money. This function returns ONLY
-- the caller's own rate overrides (not Aadhaar/mobile), so the worker app can
-- show the amount for each lot. Lot-level rates (lots.rates) are already readable
-- by any signed-in user and are used as the fallback.
-- ============================================================================
create or replace function public.my_worker_rates()
  returns jsonb language sql security definer set search_path = public stable as $$
  select coalesce(
    (select wp.rates
       from public.worker_private wp
       join public.workers w on w.id = wp.worker_id
      where w.user_id = auth.uid()
      limit 1),
    '{}'::jsonb);
$$;

grant execute on function public.my_worker_rates() to authenticated;
-- end of patch-031
