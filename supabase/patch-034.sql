-- ============================================================================
-- patch-034: Shop can create the Factory lot (run AFTER patch-033)
--
-- A Factory challan is created by a shop / shop_manager user (patch-027 gave
-- them raw_challan + raw_challan_line). Creating it must ALSO create the
-- stitching lot -> lots + lot_groups + lot_lines. Those three tables only let
-- admin | cutting INSERT, so for a shop user the challan saved but the lot
-- insert was blocked by RLS: the challan was never "sent to the factory" and
-- no lot appeared. Allow shop | shop_manager to INSERT the lot and its groups
-- and lines. Reading, stage updates and closing are unchanged (workers/admin).
-- ============================================================================

drop policy if exists p_lots_shop_insert on public.lots;
create policy p_lots_shop_insert on public.lots for insert
  with check (user_has_role('shop') or user_has_role('shop_manager'));

drop policy if exists p_groups_shop_insert on public.lot_groups;
create policy p_groups_shop_insert on public.lot_groups for insert
  with check (user_has_role('shop') or user_has_role('shop_manager'));

drop policy if exists p_lines_shop_insert on public.lot_lines;
create policy p_lines_shop_insert on public.lot_lines for insert
  with check (user_has_role('shop') or user_has_role('shop_manager'));

-- end of patch-034
