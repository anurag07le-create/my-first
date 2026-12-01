-- Per-stage permissions for jobbers vs incharges.
-- A jobber EDITS (submits at) their stage; an incharge EDITS + ADVANCES it.
create or replace function public.role_edits_stage(r app_role, stg smallint) returns boolean
  language sql immutable as $$
  select case r
    when 'stitching'       then stg = 1
    when 'trimming'        then stg = 3
    when 'packing'         then stg = 4
    when 'qc'              then stg = 2
    when 'stitch_incharge' then stg = 0 or stg = 1
    when 'trim_incharge'   then stg = 3
    when 'pack_incharge'   then stg = 4
    else false end;
$$;

-- which stage a role may advance FROM (to stage+1)
create or replace function public.role_advances_from(r app_role, stg smallint) returns boolean
  language sql immutable as $$
  select case r
    when 'qc'              then stg = 2
    when 'stitch_incharge' then stg = 0 or stg = 1
    when 'trim_incharge'   then stg = 3
    when 'pack_incharge'   then stg = 4
    else false end;
$$;

create or replace function public.user_can_edit_stage(stg smallint) returns boolean
  language sql stable security definer set search_path = public as $$
  select is_admin() or exists (
    select 1 from unnest(user_roles()) as rr(r) where role_edits_stage(rr.r, stg));
$$;

create or replace function public.user_can_advance(stg smallint) returns boolean
  language sql stable security definer set search_path = public as $$
  select is_admin() or exists (
    select 1 from unnest(user_roles()) as rr(r) where role_advances_from(rr.r, stg));
$$;

drop policy if exists p_lines_worker on public.lot_lines;
create policy p_lines_worker on public.lot_lines for update
  using (user_can_edit_stage(stage))
  with check (user_can_edit_stage(stage) or user_can_advance((stage - 1)::smallint));

-- only an admin or a role allowed to advance that stage may move a line forward
create or replace function public.lines_guard() returns trigger
  language plpgsql security definer set search_path = public as $$
begin
  if new.stage > old.stage and not (is_admin() or user_can_advance(old.stage)) then
    new.stage := old.stage;
  end if;
  return new;
end $$;
