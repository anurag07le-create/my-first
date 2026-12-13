-- ============================================================================
-- patch-026: second shop role — Shop Manager
--
-- Two shop roles now:
--   * shop          -> "Shop admin": full shop access INCLUDING Settings
--                      (challan-number series + firm letterhead).
--   * shop_manager  -> "Shop manager": full day-to-day shop access (stock inward,
--                      challans, receive goods, history, add fabrics/jobbers) but
--                      NOT the Settings screen (series + letterhead stay admin-only).
--
-- A new enum value can't be USED in the same transaction that ADDS it, so this
-- file only adds the value. Run it FIRST, on its own; the policies & trigger that
-- reference 'shop_manager' live in patch-027.sql.
-- ============================================================================

alter type app_role add value if not exists 'shop_manager';

-- end of patch-026
