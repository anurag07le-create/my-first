alter table lot_lines add column if not exists pending_qty int;
alter table lot_lines add column if not exists pending_reason text;
alter table lot_lines add column if not exists pending_photo text;
alter table lot_lines add column if not exists pending_by uuid;
alter table lot_lines add column if not exists pending_at timestamptz;

-- Only an admin may advance a line's stage (i.e. approve). Workers can write
-- their pending submission at the same stage but cannot advance it themselves.
create or replace function lines_guard() returns trigger
language plpgsql security definer set search_path=public as $$
begin
  if not is_admin() and new.stage > old.stage then
    new.stage := old.stage;
  end if;
  return new;
end $$;
drop trigger if exists trg_lines_guard on lot_lines;
create trigger trg_lines_guard before update on lot_lines
  for each row execute function lines_guard();
