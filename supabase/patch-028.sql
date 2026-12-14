-- ============================================================================
-- patch-028: approving a login also makes the person an assignable WORKER
--
-- Problem: approving an access request only set the profile's role. The Team
-- list (people) and the lot-assignment picker both read the `workers` table,
-- filtered by work type — so an approved jobber never appeared there and could
-- not be assigned to a stage.
--
-- Fix: admin_set_roles now also creates/links a `workers` row for that login and
-- fills its work types from the role(s):
--   stitching -> top, pant   trimming -> trim   packing -> iron
--   cutting   -> cut         qc       -> qc
-- Existing worker rows are augmented (types merged, never wiped) and reactivated.
-- Manager/admin/shop roles add no work type, so they don't become jobbers.
-- Both the app and the website call this RPC, so this fixes both.
-- ============================================================================

create or replace function public.admin_set_roles(p_user_id uuid, p_roles app_role[])
  returns void language plpgsql security definer set search_path = public as $$
declare
  wtypes work_type[] := '{}';
  r app_role;
  p record;
  wid uuid;
begin
  if not is_admin() then raise exception 'Not authorized'; end if;

  update public.profiles
     set roles = coalesce(p_roles, '{}'),
         role = case when 'admin' = any(p_roles) then 'admin'::app_role
                     when array_length(p_roles, 1) >= 1 then p_roles[1]
                     else null end,
         status = case when array_length(p_roles, 1) >= 1 then 'active' else status end,
         role_requested = null
   where id = p_user_id;

  -- work types this person can be assigned, derived from their roles
  foreach r in array coalesce(p_roles, '{}'::app_role[]) loop
    if    r = 'stitching' then wtypes := wtypes || array['top','pant']::work_type[];
    elsif r = 'trimming'  then wtypes := wtypes || array['trim']::work_type[];
    elsif r = 'packing'   then wtypes := wtypes || array['iron']::work_type[];
    elsif r = 'cutting'   then wtypes := wtypes || array['cut']::work_type[];
    elsif r = 'qc'        then wtypes := wtypes || array['qc']::work_type[];
    end if;
  end loop;
  select array(select distinct unnest(wtypes)) into wtypes; -- de-dup

  if array_length(wtypes, 1) >= 1 then
    select * into p from public.profiles where id = p_user_id;
    select id into wid from public.workers where user_id = p_user_id limit 1;
    if wid is null then
      insert into public.workers (workshop_id, user_id, full_name, mobile, photo_url, types, alter_no, is_active)
      values (
        coalesce(p.workshop_id, (select id from public.workshops limit 1)),
        p_user_id,
        coalesce(nullif(p.full_name, ''), 'Worker'),
        coalesce(p.mobile, ''),
        coalesce(p.photo_url, ''),
        wtypes,
        p.alter_no,
        true
      );
    else
      update public.workers
         set types = array(select distinct unnest(types || wtypes)), -- merge, keep manual ones
             is_active = true
       where id = wid;
    end if;
  end if;
end $$;

-- end of patch-028
