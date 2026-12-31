-- patch-042: handwork challans become multi-jobber (legs) and link by design no.
--
-- A handwork challan can now be sent to several jobbers in sequence (embroidery
-- → handwork → …). Each "leg" is one jobber: { jobber, work_type, given,
-- received, rate, date_out, received_at }. `closed` marks the whole challan
-- complete (the user stops forwarding). Linking to the shop (raw) challan is now
-- automatic by matching design_no — no stored link needed (raw_challan.handwork_id
-- from patch-040 is left in place but no longer used).
--
-- Safe to run more than once.

alter table outside_work add column if not exists legs jsonb not null default '[]'::jsonb;
alter table outside_work add column if not exists closed boolean not null default false;

-- Design-number lookups power the automatic handwork <-> shop-challan link.
create index if not exists idx_outside_work_design on outside_work(design_no);
create index if not exists idx_raw_challan_design on raw_challan(design_no);
