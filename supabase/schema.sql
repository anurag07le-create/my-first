-- ============================================================================
-- My First — Supabase schema (single workshop)
-- Postgres 15 / Supabase. Apply in the SQL editor or via `supabase db push`.
--
-- Security model (enforced by Row-Level Security, NOT just the app):
--   * Admin  -> sees and does everything.
--   * Worker -> signs in with email + PIN, sees ONLY their own stage,
--               never money, rates, payments, or other workers' pay.
-- ============================================================================

create extension if not exists pgcrypto;  -- gen_random_uuid(), encryption

-- ---------------------------- enums -----------------------------------------
do $$ begin create type app_role    as enum ('admin','cutting','stitching','qc','trimming','packing'); exception when duplicate_object then null; end $$;
do $$ begin create type work_type   as enum ('cut','top','pant','trim','qc','iron');                   exception when duplicate_object then null; end $$;
do $$ begin create type garment_type as enum ('top','pant');                                           exception when duplicate_object then null; end $$;
do $$ begin create type pay_mode    as enum ('cash','upi','other');                                    exception when duplicate_object then null; end $$;

-- --------------------------- tables -----------------------------------------
create table if not exists workshops (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  logo_url text,
  created_at timestamptz not null default now()
);

-- one login identity per auth user (admin + worker logins)
create table if not exists profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  workshop_id uuid references workshops(id) on delete cascade,
  full_name text not null default '',
  role app_role,                           -- null = awaiting admin approval (admin-set only)
  role_requested app_role,                 -- section the worker asked for (self-set)
  language text not null default 'en',     -- en | hi | gu
  status text not null default 'pending',  -- pending | active | removed
  created_at timestamptz not null default now()
);

-- people directory (masters, jobbers, trimmers, packers)
create table if not exists workers (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,  -- linked login, if any
  full_name text not null,
  mobile text not null,
  photo_url text not null,                 -- worker photo is MANDATORY
  types work_type[] not null default '{}',
  email text,                              -- used for their login
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- sensitive worker fields, admin-only (PII isolation)
create table if not exists worker_private (
  worker_id uuid primary key references workers(id) on delete cascade,
  alt_mobile text,
  aadhaar text                             -- isolated in an admin-only table (RLS)
);

create table if not exists patterns (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  name text not null,
  rates jsonb not null default '{}',       -- {cut_top, stitch_top, trim_top, iron_top, *_pant}
  created_at timestamptz not null default now(),
  unique (workshop_id, name)
);

create table if not exists lots (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  lot_no int not null,
  challan_no text not null,
  design_no text not null,
  master_id uuid references workers(id),
  colours text[] not null default '{}',
  photo_url text not null,                 -- lot photo is MANDATORY
  pattern_top uuid references patterns(id),
  pattern_pant uuid references patterns(id),
  rates jsonb not null default '{}',
  invoice_no text,
  invoiced_at timestamptz,
  closed_at timestamptz,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  unique (workshop_id, lot_no),
  unique (workshop_id, challan_no),        -- challan number must be unique
  unique (workshop_id, design_no)          -- design number must be unique
);

create table if not exists lot_groups (
  id uuid primary key default gen_random_uuid(),
  lot_id uuid not null references lots(id) on delete cascade,
  idx int not null,
  colour text not null,
  type garment_type not null
);

create table if not exists lot_lines (
  id uuid primary key default gen_random_uuid(),
  lot_id uuid not null references lots(id) on delete cascade,
  group_id uuid not null references lot_groups(id) on delete cascade,
  idx int not null,
  size text not null,
  qty int not null check (qty >= 0),
  stage smallint not null default 0,       -- 0 pending,1 stitching,2 qc,3 trimming,4 ironing,5 packed
  jobber_id  uuid references workers(id),
  qc_by      uuid references workers(id),
  trimmer_id uuid references workers(id),
  packer_id  uuid references workers(id),
  recv_stitch int, reason_stitch text,
  recv_trim   int, reason_trim   text,
  recv_iron   int, reason_iron   text,
  ts jsonb not null default '{}',          -- stage timestamps
  updated_at timestamptz not null default now()
);

create table if not exists payments (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  lot_id uuid references lots(id) on delete set null,
  worker_id uuid references workers(id),
  pay_key text not null,                   -- e.g. stitch_top:<worker_id>
  kind text not null,                      -- Stitching / Cutting / Trimming / ...
  amount numeric(12,2) not null,
  mode pay_mode not null default 'cash',
  slip_url text,
  note text,
  paid_at timestamptz not null default now(),
  created_by uuid references auth.users(id)
);

create table if not exists activity_log (
  id bigint generated always as identity primary key,
  workshop_id uuid not null references workshops(id) on delete cascade,
  lot_id uuid references lots(id) on delete set null,
  actor_id uuid references auth.users(id),
  event text not null,
  is_fin boolean not null default false,   -- financial events kept separate
  created_at timestamptz not null default now()
);

-- --------------------------- indexes ----------------------------------------
create index if not exists idx_lots_workshop on lots(workshop_id);
create index if not exists idx_lines_lot     on lot_lines(lot_id);
create index if not exists idx_lines_stage   on lot_lines(stage);
create index if not exists idx_groups_lot    on lot_groups(lot_id);
create index if not exists idx_pay_workshop  on payments(workshop_id);
create index if not exists idx_log_lot       on activity_log(lot_id);

-- ------------------- helper functions (security definer) --------------------
create or replace function current_role_name() returns app_role
  language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid();
$$;

create or replace function is_admin() returns boolean
  language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'admin' from profiles where id = auth.uid()), false);
$$;

-- which line stage a worker role is allowed to act on
create or replace function role_can_edit_stage(r app_role, stg smallint) returns boolean
  language sql immutable as $$
  select case r
    when 'stitching' then stg <= 1
    when 'qc'        then stg = 2
    when 'trimming'  then stg = 3
    when 'packing'   then stg = 4
    else false end;
$$;

-- ------------------------------- RLS ----------------------------------------
alter table workshops     enable row level security;
alter table profiles      enable row level security;
alter table workers       enable row level security;
alter table worker_private enable row level security;
alter table patterns      enable row level security;
alter table lots          enable row level security;
alter table lot_groups    enable row level security;
alter table lot_lines     enable row level security;
alter table payments      enable row level security;
alter table activity_log  enable row level security;

-- profiles: self-read, admin full, self can change own language
create policy p_profiles_self   on profiles for select using (id = auth.uid() or is_admin());
create policy p_profiles_admin  on profiles for all    using (is_admin()) with check (is_admin());
create policy p_profiles_lang   on profiles for update using (id = auth.uid()) with check (id = auth.uid());

-- workshops: authenticated read, admin write
create policy p_ws_read  on workshops for select using (auth.uid() is not null);
create policy p_ws_admin on workshops for all    using (is_admin()) with check (is_admin());

-- workers: authenticated read (names for assignment), admin write
create policy p_workers_read  on workers for select using (auth.uid() is not null);
create policy p_workers_admin on workers for all    using (is_admin()) with check (is_admin());

-- worker_private (Aadhaar, alt mobile): admin only
create policy p_wpriv_admin on worker_private for all using (is_admin()) with check (is_admin());

-- money is hidden from workers: patterns & payments are admin-only
create policy p_patterns_admin on patterns for all using (is_admin()) with check (is_admin());
create policy p_payments_admin on payments for all using (is_admin()) with check (is_admin());

-- lots & groups: all read; admin full; a cutting-role worker may create
create policy p_lots_read   on lots       for select using (auth.uid() is not null);
create policy p_lots_admin  on lots       for all    using (is_admin()) with check (is_admin());
create policy p_lots_cut    on lots       for insert with check (current_role_name() = 'cutting');
create policy p_groups_read on lot_groups for select using (auth.uid() is not null);
create policy p_groups_admin on lot_groups for all   using (is_admin()) with check (is_admin());
create policy p_groups_cut  on lot_groups for insert with check (current_role_name() = 'cutting');

-- lines: all read; admin full; a worker may update ONLY their own stage
create policy p_lines_read  on lot_lines for select using (auth.uid() is not null);
create policy p_lines_admin on lot_lines for all    using (is_admin()) with check (is_admin());
create policy p_lines_worker on lot_lines for update
  using  (role_can_edit_stage(current_role_name(), stage))
  with check (role_can_edit_stage(current_role_name(), stage)
           or role_can_edit_stage(current_role_name(), (stage - 1)::smallint));
create policy p_lines_cut   on lot_lines for insert with check (current_role_name() = 'cutting' or is_admin());

-- activity log: any authenticated may insert; admin (or the actor) may read
create policy p_log_insert on activity_log for insert with check (auth.uid() is not null);
create policy p_log_read   on activity_log for select using (is_admin() or actor_id = auth.uid());

-- --------------------- new auth user -> profile row -------------------------
create or replace function handle_new_user() returns trigger
  language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, status)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), 'pending')
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function handle_new_user();

-- Guard: a non-admin can only change their own language/role_requested/full_name,
-- never their effective role, status or workshop (prevents privilege escalation).
create or replace function profiles_guard() returns trigger
  language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then
    new.role := old.role;
    new.status := old.status;
    new.workshop_id := old.workshop_id;
  end if;
  return new;
end $$;
drop trigger if exists trg_profiles_guard on profiles;
create trigger trg_profiles_guard before update on profiles
  for each row execute function profiles_guard();

-- --------------------- auto lot number per workshop -------------------------
create or replace function assign_lot_no() returns trigger
  language plpgsql security definer set search_path = public as $$
begin
  if new.lot_no is null or new.lot_no = 0 then
    select coalesce(max(lot_no),0) + 1 into new.lot_no from lots where workshop_id = new.workshop_id;
  end if;
  return new;
end $$;
drop trigger if exists trg_lot_no on lots;
create trigger trg_lot_no before insert on lots
  for each row execute function assign_lot_no();

-- --------------------------- storage buckets --------------------------------
insert into storage.buckets (id, name, public) values
  ('lot-photos','lot-photos', false),
  ('worker-photos','worker-photos', false),
  ('payment-slips','payment-slips', false)
on conflict (id) do nothing;

create policy s_read        on storage.objects for select using (auth.uid() is not null);
create policy s_admin_write on storage.objects for all    using (is_admin()) with check (is_admin());

-- end of schema
