-- A lot creator (Cutting access) needs the same lot-creation power as admin:
-- read the rate patterns (to pick one) and update the lot's rates on create.
drop policy if exists p_patterns_read_cut on public.patterns;
create policy p_patterns_read_cut on public.patterns for select
  using (is_admin() or user_has_role('cutting'));

drop policy if exists p_lots_cut_update on public.lots;
create policy p_lots_cut_update on public.lots for update
  using (user_has_role('cutting')) with check (user_has_role('cutting'));
