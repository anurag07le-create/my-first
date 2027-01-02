-- patch-040: Handwork becomes a standalone, design-based challan module and
-- links into the shop (raw) challan.
--
-- Handwork / outside jobs are no longer tied to a factory lot. Each handwork
-- challan now carries its own design number and jobber; it is created, sent,
-- received and closed in the standalone Handwork section, then optionally
-- linked to a shop challan when that challan is created. Still reference-only
-- — it NEVER affects pay.
--
-- Safe to run more than once.

-- 1) outside_work: no longer tied to a lot; gains its own design number.
alter table outside_work alter column lot_id drop not null;
alter table outside_work add column if not exists design_no text;

-- 2) shop (raw) challan: optional link to a handwork challan.
alter table raw_challan
  add column if not exists handwork_id uuid references outside_work(id) on delete set null;

create index if not exists idx_raw_challan_handwork on raw_challan(handwork_id);
