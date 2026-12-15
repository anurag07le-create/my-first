-- ============================================================================
-- patch-029: two new roles — sample_approver and viewer.
--   * sample_approver : approves cutting samples before a lot can be stitched.
--   * viewer          : read-only access to the sides they're given (no money,
--                       no create/edit/assign/approve/delete).
-- A new enum value can't be USED in the same transaction that ADDS it, so this
-- file only adds them. Run it FIRST; the rest is in patch-030.
-- ============================================================================
alter type app_role add value if not exists 'sample_approver';
alter type app_role add value if not exists 'viewer';
-- end of patch-029
