-- patch-047: cut patterns — a reusable cutting style applied to ANY fabric.
--
-- A cut pattern is a named style carrying a Top cut and a Bottom cut (metres per
-- piece). On a new challan you pick a cut pattern and it fills the top/bottom
-- cut, whatever fabric is chosen. This replaces the per-fabric average cut
-- (patch-043's fabric_types.avg_cut is left in place but no longer used).
--
-- Safe to run more than once.

create table if not exists cut_patterns (
  id          uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  name        text not null default '',
  top_cut     numeric,
  bottom_cut  numeric,
  created_at  timestamptz not null default now()
);

create index if not exists idx_cut_patterns_ws on cut_patterns(workshop_id);

alter table cut_patterns enable row level security;

drop policy if exists p_cutpat_read on cut_patterns;
create policy p_cutpat_read on cut_patterns for select using (auth.uid() is not null);

drop policy if exists p_cutpat_admin on cut_patterns;
create policy p_cutpat_admin on cut_patterns for all using (is_admin()) with check (is_admin());

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'cut_patterns'
  ) then
    alter publication supabase_realtime add table cut_patterns;
  end if;
end $$;
