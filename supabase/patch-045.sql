-- patch-045: Dupatta module, part 1 — raw dupatta stock (inward + inventory).
--
-- Dupattas are counted in PIECES (not metres). This table is the stock ledger:
-- each row adds pieces of a design/colour. Later parts add dying challans and
-- attachment to shop challans, which will draw down from this stock.
--
-- Safe to run more than once.

create table if not exists dupatta_stock (
  id          uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  design_no   text not null default '',
  colour      text not null default '',
  pieces      int  not null default 0,
  note        text,
  created_by  uuid references profiles(id),
  created_at  timestamptz not null default now()
);

create index if not exists idx_dupatta_stock_ws on dupatta_stock(workshop_id);

alter table dupatta_stock enable row level security;

drop policy if exists p_dupatta_read on dupatta_stock;
create policy p_dupatta_read on dupatta_stock for select using (auth.uid() is not null);

drop policy if exists p_dupatta_admin on dupatta_stock;
create policy p_dupatta_admin on dupatta_stock for all using (is_admin()) with check (is_admin());

-- live updates for the Dupatta screen
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'dupatta_stock'
  ) then
    alter publication supabase_realtime add table dupatta_stock;
  end if;
end $$;
