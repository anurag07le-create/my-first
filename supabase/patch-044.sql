-- patch-044: add-on tasks on challans.
--
-- A shop challan is now created "plain" (job_type 'pending', no jobber, no lot).
-- Add-on work is then assigned to it: Factory (creates the lot — job_type flips
-- to 'factory'), or a Jobber / Outside party (an outside_work row linked to the
-- challan). A challan with no assignment shows in the Add-on task list.
--
-- outside_work gains a link to its challan. The standalone Handwork module is
-- retired; its send/receive flow now lives as a challan add-on.
--
-- Safe to run more than once.

alter table outside_work
  add column if not exists challan_id uuid references raw_challan(id) on delete cascade;

create index if not exists idx_outside_work_challan on outside_work(challan_id);
