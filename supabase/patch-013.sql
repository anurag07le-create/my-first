-- Multi-role: one person can hold several accesses (stitching, qc, trimming,
-- packing, cutting, admin). Backward compatible: the legacy single `role` still
-- works and is kept in sync as the "primary" role for shell routing.
alter table public.profiles add column if not exists roles app_role[] not null default '{}';
update public.profiles set roles = array[role] where role is not null and roles = '{}';

-- the caller's full role set (array + legacy single role, de-duplicated)
create or replace function public.user_roles() returns app_role[]
  language sql stable security definer set search_path = public as $$
  select coalesce(
    (select case when p.role is not null and not (p.role = any(p.roles))
                 then p.roles || p.role else p.roles end
     from profiles p where p.id = auth.uid()),
    '{}'::app_role[]);
$$;

create or replace function public.is_admin() returns boolean
  language sql stable security definer set search_path = public as $$
  select coalesce((select 'admin' = any(user_roles())), false);
$$;

create or replace function public.user_has_role(want app_role) returns boolean
  language sql stable security definer set search_path = public as $$
  select want = any(user_roles());
$$;

create or replace function public.user_can_edit_stage(stg smallint) returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (select 1 from unnest(user_roles()) as rr(r) where role_can_edit_stage(rr.r, stg));
$$;

drop policy if exists p_lines_worker on public.lot_lines;
create policy p_lines_worker on public.lot_lines for update
  using (user_can_edit_stage(stage))
  with check (user_can_edit_stage(stage) or user_can_edit_stage((stage - 1)::smallint));

drop policy if exists p_lots_cut on public.lots;
create policy p_lots_cut on public.lots for insert with check (user_has_role('cutting'));

drop policy if exists p_groups_cut on public.lot_groups;
create policy p_groups_cut on public.lot_groups for insert with check (user_has_role('cutting'));

drop policy if exists p_lines_cut on public.lot_lines;
create policy p_lines_cut on public.lot_lines for insert with check (user_has_role('cutting') or is_admin());

-- a non-admin cannot change their own roles either
create or replace function public.profiles_guard() returns trigger
  language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then
    new.role := old.role;
    new.roles := old.roles;
    new.status := old.status;
    new.workshop_id := old.workshop_id;
  end if;
  return new;
end $$;

-- admin sets a person's roles; primary `role` mirrors the array for shell routing.
create or replace function public.admin_set_roles(p_user_id uuid, p_roles app_role[])
  returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Not authorized'; end if;
  update public.profiles
     set roles = coalesce(p_roles, '{}'),
         role = case when 'admin' = any(p_roles) then 'admin'::app_role
                     when array_length(p_roles,1) >= 1 then p_roles[1]
                     else null end,
         status = case when array_length(p_roles,1) >= 1 then 'active' else status end,
         role_requested = null
   where id = p_user_id;
end $$;
