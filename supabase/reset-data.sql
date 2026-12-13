-- ============================================================================
-- reset-data.sql  —  GO-LIVE DATA RESET  (PERMANENT, NO UNDO)
--
-- KEEPS:
--   * the workshop
--   * the firm letterhead / GST / mobile / printed rules + challan-number series
--     (shop_settings) — so you don't retype the TM Textiles header
--   * exactly two admin logins: bharatranwani@gmail.com and demo.admin@myfirst.app
--
-- DELETES everything else — all stock inward, lots, challans, fabrics, jobbers,
-- all Factory lots/production, payments, advances, expenses, workers, rate
-- patterns, activity history, uploaded photos, AND every other login.
--
-- Run this as ONE block in the Supabase SQL editor. It is wrapped in a
-- transaction: if anything errors, nothing is deleted.
-- ============================================================================
begin;

-- 1) all transactional + setup data (sequences restarted, so numbering is fresh)
truncate table
  raw_challan_line, raw_challan, raw_lots, raw_inward,
  fabric_types, raw_jobbers, expenses,
  lot_lines, lot_groups, lots,
  payments, advances, activity_log,
  worker_private, workers, patterns
  restart identity cascade;

-- NOTE: uploaded photos/slips in storage are NOT deleted here — Supabase blocks
-- direct deletes on storage.objects (use the Storage API instead). The old files
-- just become harmless orphans (no DB row points to them). Clear them separately
-- via the Storage dashboard or API if you want the buckets empty.

-- 2) remove every login EXCEPT the two admins (profiles cascade on user delete)
delete from auth.users
 where lower(email) not in ('bharatranwani@gmail.com', 'demo.admin@myfirst.app');

-- 4) make sure the two kept logins are active admins
update public.profiles p
   set status = 'active',
       role = 'admin',
       roles = array['admin']::app_role[],
       role_requested = null
  from auth.users u
 where u.id = p.id
   and lower(u.email) in ('bharatranwani@gmail.com', 'demo.admin@myfirst.app');

commit;
-- end of reset-data.sql
