-- ============================================================================
-- patch-035: Shop can read rate patterns (run AFTER patch-034)
--
-- A Factory challan is created by a shop / shop_manager user, and now lets them
-- pick a Top / Pant rate pattern whose rates are copied onto the lot (so cutting
-- and the other stage pay compute). The patterns table only allowed admin |
-- cutting to SELECT, so for a shop user the pattern dropdowns were empty and the
-- rate copy read nothing. Allow shop | shop_manager to READ patterns. (Writing
-- patterns stays admin-only.)
-- ============================================================================

drop policy if exists p_patterns_read_shop on public.patterns;
create policy p_patterns_read_shop on public.patterns for select
  using (user_has_role('shop') or user_has_role('shop_manager'));

-- end of patch-035
