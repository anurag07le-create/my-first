-- patch-039: outside / handwork job challans
--
-- Embroidery, handwork, computer work, accessories, or any outside job sent out
-- against a lot. It is reference-only and NEVER affects pay. Each row is tied to
-- one lot (so it carries that lot's design number) and shows up on the lot's
-- challan PDF. `given` / `received` hold pieces per colour.
--
-- Safe to run more than once.

create table if not exists outside_work (
  id          uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  lot_id      uuid not null references lots(id) on delete cascade,
  party       text not null default '',           -- jobber / outside party name
  work_type   text not null default '',           -- optional label: embroidery / handwork / computer / accessories
  given       jsonb not null default '{}'::jsonb,  -- { colour: pieces } issued
  received    jsonb not null default '{}'::jsonb,  -- { colour: pieces } returned
  rate        numeric,                             -- agreed rate (reference only)
  note        text,
  date_out    date not null default current_date,
  received_at date,
  created_by  uuid references profiles(id),
  created_at  timestamptz not null default now()
);

create index if not exists idx_outwork_lot on outside_work(lot_id);
create index if not exists idx_outwork_ws  on outside_work(workshop_id);

alter table outside_work enable row level security;

-- read: any authenticated user (so it renders on lot views + PDFs)
drop policy if exists p_outwork_read on outside_work;
create policy p_outwork_read on outside_work for select using (auth.uid() is not null);

-- admin: full access
drop policy if exists p_outwork_admin on outside_work;
create policy p_outwork_admin on outside_work for all using (is_admin()) with check (is_admin());

-- a cutting-role manager (the lot creator) may create and update (receive-back)
drop policy if exists p_outwork_cut_ins on outside_work;
create policy p_outwork_cut_ins on outside_work for insert
  with check (current_role_name() = 'cutting' or is_admin());

drop policy if exists p_outwork_cut_upd on outside_work;
create policy p_outwork_cut_upd on outside_work for update
  using (current_role_name() = 'cutting' or is_admin())
  with check (current_role_name() = 'cutting' or is_admin());
