-- ============================================================================
-- patch-020: Shop side (raw-material / cloth tracking) + Expenses & salaries
--
-- The app now has two sides after login:
--   * Factory  -> the existing stitching-production app (unchanged).
--   * Shop     -> raw-material: fabric types, stock inward (cloth received from a
--                 party), stock challan (cloth handed to a cutting master/jobber
--                 with a size plan + printed challan), receive goods back, stock
--                 view and history. All metres-based, shared on the server.
--
-- Access: a new `shop` role. Admin sees both sides; others see Shop only if they
-- hold `shop`. Expenses & manager salaries are a Factory admin section (money).
-- ============================================================================

-- 1) new role -------------------------------------------------------------
alter type app_role add value if not exists 'shop';

-- 2) shop tables ----------------------------------------------------------

-- fabric / material types, grouped Top vs Bottom
create table if not exists fabric_types (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  name text not null,
  cat text not null check (cat in ('top','bottom')),   -- Top / Bottom material
  created_at timestamptz not null default now(),
  unique (workshop_id, name, cat)
);

-- cutting masters / jobbers for the shop (free-standing from factory workers)
create table if not exists raw_jobbers (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  name text not null,
  gst text,
  mobile text,
  created_at timestamptz not null default now(),
  unique (workshop_id, name)
);

-- one stock-inward receipt from a party (one fabric type, one or more colours)
create table if not exists raw_inward (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  inw_date date not null default current_date,
  party text,
  party_challan_no text,
  party_bill_no text,
  bill_date date,
  fabric_type_id uuid references fabric_types(id) on delete set null,
  photo_url text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

-- one colour lot within an inward: the lumps (lengths in metres) received
create table if not exists raw_lots (
  id uuid primary key default gen_random_uuid(),
  inward_id uuid not null references raw_inward(id) on delete cascade,
  workshop_id uuid not null references workshops(id) on delete cascade,
  colour text not null default '',
  metres numeric(12,2) not null default 0,     -- total received = sum of lumps
  rolls jsonb not null default '[]',           -- the individual lump lengths
  created_at timestamptz not null default now()
);

-- a stock challan: cloth handed to a jobber (or taken into the factory)
create table if not exists raw_challan (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  challan_no text,
  design_no text,
  ch_date date not null default current_date,
  return_date date,
  job_type text not null default 'outside',    -- outside | factory
  cutting_type text,
  jobber_id uuid references raw_jobbers(id) on delete set null,
  top_cut numeric(10,2),                        -- metres per piece, top
  bottom_cut numeric(10,2),                     -- metres per piece, bottom
  astar text,
  length_inch text,
  factory_lot_no int,                           -- assigned when it becomes a factory lot
  recv_date date,                               -- goods received back on
  recv_note text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

-- one colour line within a challan (cloth used + size plan + pieces received)
create table if not exists raw_challan_line (
  id uuid primary key default gen_random_uuid(),
  challan_id uuid not null references raw_challan(id) on delete cascade,
  raw_lot_id uuid references raw_lots(id) on delete set null,
  workshop_id uuid not null references workshops(id) on delete cascade,
  colour text not null default '',
  cat text not null default 'top',
  metres_used numeric(12,2) not null default 0,
  metres_per_piece numeric(10,2) not null default 0,
  sizes jsonb not null default '[0,0,0,0]',     -- [M, L, XL, XXL] sent
  pieces int not null default 0,
  left_m numeric(12,2) not null default 0,      -- cloth to return
  recv_sizes jsonb,                             -- [M, L, XL, XXL] received back
  created_at timestamptz not null default now()
);

-- shop challan header (firm / address / rules printed on the PDF)
create table if not exists shop_settings (
  workshop_id uuid primary key references workshops(id) on delete cascade,
  firm text,
  address text,
  terms text
);

-- 3) expenses & manager salaries (Factory admin, money) -------------------
create table if not exists expenses (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  kind text not null default 'other',          -- vendor | rent | electricity | salary | other
  amount numeric(12,2) not null default 0,
  payee text,                                   -- vendor / landlord / manager name
  worker_id uuid references workers(id) on delete set null,  -- salary: which person (optional)
  period text,                                  -- salary month, e.g. 2026-12
  note text,
  bill_no text,
  spent_on date not null default current_date,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

-- 4) indexes --------------------------------------------------------------
create index if not exists idx_fabric_ws     on fabric_types(workshop_id);
create index if not exists idx_rawjob_ws      on raw_jobbers(workshop_id);
create index if not exists idx_inward_ws      on raw_inward(workshop_id);
create index if not exists idx_rawlots_inw    on raw_lots(inward_id);
create index if not exists idx_rawlots_ws     on raw_lots(workshop_id);
create index if not exists idx_challan_ws     on raw_challan(workshop_id);
create index if not exists idx_chline_ch      on raw_challan_line(challan_id);
create index if not exists idx_chline_lot     on raw_challan_line(raw_lot_id);
create index if not exists idx_expenses_ws    on expenses(workshop_id);

-- 5) RLS ------------------------------------------------------------------
alter table fabric_types      enable row level security;
alter table raw_jobbers       enable row level security;
alter table raw_inward        enable row level security;
alter table raw_lots          enable row level security;
alter table raw_challan       enable row level security;
alter table raw_challan_line  enable row level security;
alter table shop_settings     enable row level security;
alter table expenses          enable row level security;

-- shop tables: admin or anyone with the `shop` role may read & write
do $$
declare t text;
begin
  foreach t in array array['fabric_types','raw_jobbers','raw_inward','raw_lots',
                            'raw_challan','raw_challan_line','shop_settings']
  loop
    execute format('drop policy if exists p_%s_shop on public.%I', t, t);
    execute format(
      'create policy p_%s_shop on public.%I for all using (is_admin() or user_has_role(''shop'')) with check (is_admin() or user_has_role(''shop''))',
      t, t);
  end loop;
end $$;

-- expenses & salaries: admin only (money is never shown to non-admins)
drop policy if exists p_expenses_admin on public.expenses;
create policy p_expenses_admin on public.expenses for all
  using (is_admin()) with check (is_admin());

-- 6) storage bucket for inward pictures -----------------------------------
insert into storage.buckets (id, name, public) values ('raw-photos','raw-photos', false)
on conflict (id) do nothing;

-- shop-role users may upload/read raw-material pictures (read already covered)
drop policy if exists s_shop_raw on storage.objects;
create policy s_shop_raw on storage.objects for all
  using (bucket_id = 'raw-photos' and (is_admin() or user_has_role('shop')))
  with check (bucket_id = 'raw-photos' and (is_admin() or user_has_role('shop')));

-- end of patch-020
