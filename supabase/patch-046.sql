-- patch-046: Dupatta module, parts 2-3 — dying challans + attaching to shop challans.
--
-- Flow: raw dupatta stock (patch-045) -> sent out for DYING (dupatta_dying) ->
-- received back dyed -> ATTACHED to a top/bottom shop challan (dupatta_attach).
-- Balances are a ledger:
--   raw available  = sum(dupatta_stock.pieces) - sum(dupatta_dying.pieces_sent)
--   dyed available = sum(dupatta_dying.pieces_received) - sum(dupatta_attach.pieces)
--
-- Safe to run more than once.

-- sent out for dying, then received back dyed
create table if not exists dupatta_dying (
  id              uuid primary key default gen_random_uuid(),
  workshop_id     uuid not null references workshops(id) on delete cascade,
  dyer            text not null default '',          -- dyer / jobber name
  design_no       text not null default '',
  colour          text not null default '',
  pieces_sent     int  not null default 0,
  pieces_received int,                                -- null until received back
  date_out        date not null default current_date,
  received_at     date,
  note            text,
  created_by      uuid references profiles(id),
  created_at      timestamptz not null default now()
);

-- dyed dupattas attached to a shop (top/bottom) challan
create table if not exists dupatta_attach (
  id          uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  challan_id  uuid references raw_challan(id) on delete set null,
  lot_id      uuid references lots(id) on delete set null,
  design_no   text not null default '',
  pieces      int  not null default 0,
  created_by  uuid references profiles(id),
  created_at  timestamptz not null default now()
);

create index if not exists idx_dupatta_dying_ws  on dupatta_dying(workshop_id);
create index if not exists idx_dupatta_attach_ws on dupatta_attach(workshop_id);
create index if not exists idx_dupatta_attach_ch on dupatta_attach(challan_id);

alter table dupatta_dying  enable row level security;
alter table dupatta_attach enable row level security;

drop policy if exists p_dupdye_read on dupatta_dying;
create policy p_dupdye_read on dupatta_dying for select using (auth.uid() is not null);
drop policy if exists p_dupdye_admin on dupatta_dying;
create policy p_dupdye_admin on dupatta_dying for all using (is_admin()) with check (is_admin());

drop policy if exists p_dupatt_read on dupatta_attach;
create policy p_dupatt_read on dupatta_attach for select using (auth.uid() is not null);
drop policy if exists p_dupatt_admin on dupatta_attach;
create policy p_dupatt_admin on dupatta_attach for all using (is_admin()) with check (is_admin());

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='dupatta_dying') then
    alter publication supabase_realtime add table dupatta_dying;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='dupatta_attach') then
    alter publication supabase_realtime add table dupatta_attach;
  end if;
end $$;
