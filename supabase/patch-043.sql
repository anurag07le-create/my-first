-- patch-043: average cut per fabric type (the "cut pattern").
--
-- Each raw-material type can carry an average cut (metres per piece). When that
-- material is chosen on a challan, its cut auto-fills from this value instead of
-- the user typing it each time. Optional — blank falls back to the old defaults.
--
-- Safe to run more than once.

alter table fabric_types add column if not exists avg_cut numeric;
