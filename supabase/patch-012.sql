-- Allow removing a worker even after past assignments/payments.
-- Convert every workers-referencing FK that is NO ACTION/RESTRICT to SET NULL,
-- so historical rows (lots, lot_lines, payments) survive but unlink.
-- (advances + worker_private stay ON DELETE CASCADE and are left untouched.)
do $$
declare r record;
begin
  for r in
    select con.conname, rel.relname as tbl, att.attname as col
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_class frel on frel.oid = con.confrelid
    join lateral unnest(con.conkey) as k(attnum) on true
    join pg_attribute att on att.attrelid = con.conrelid and att.attnum = k.attnum
    where con.contype = 'f' and frel.relname = 'workers'
      and con.confdeltype in ('a','r')
  loop
    execute format('alter table public.%I drop constraint %I', r.tbl, r.conname);
    execute format('alter table public.%I add constraint %I foreign key (%I) references public.workers(id) on delete set null', r.tbl, r.conname, r.col);
  end loop;
end $$;
