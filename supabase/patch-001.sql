-- Patch 001: close the profiles privilege-escalation hole, add role_requested,
-- make aadhaar a plain (RLS-isolated) text column.
alter table profiles add column if not exists role_requested app_role;
alter table worker_private drop column if exists aadhaar_enc;
alter table worker_private add column if not exists aadhaar text;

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
