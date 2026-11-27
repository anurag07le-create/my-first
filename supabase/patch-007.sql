-- Patch 007: worker advances / loans ledger (admin-only money feature).
-- Outstanding balance per worker = sum(given) - sum(repaid).
create table if not exists advances (
  id uuid primary key default gen_random_uuid(),
  workshop_id uuid not null references workshops(id) on delete cascade,
  worker_id uuid not null references workers(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0),
  kind text not null check (kind in ('given','repaid')),
  note text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists idx_adv_worker on advances(worker_id);

alter table advances enable row level security;
drop policy if exists p_adv_admin on advances;
create policy p_adv_admin on advances for all using (is_admin()) with check (is_admin());

do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='advances') then
    alter publication supabase_realtime add table public.advances;
  end if;
end $$;
