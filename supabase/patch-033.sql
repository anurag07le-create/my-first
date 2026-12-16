-- ============================================================================
-- patch-033: let a worker see which of their earnings are PAID.
-- payments is admin-only; this returns ONLY the caller's own payment rows
-- (lot_id + amount), so the worker app can colour each lot paid (green) vs
-- unpaid (red). It exposes no other worker's data and no payee notes.
-- ============================================================================
create or replace function public.my_payments()
  returns table(lot_id uuid, amount numeric)
  language sql security definer set search_path = public stable as $$
  select p.lot_id, p.amount
    from public.payments p
    join public.workers w on w.id = p.worker_id
   where w.user_id = auth.uid();
$$;

grant execute on function public.my_payments() to authenticated;
-- end of patch-033
