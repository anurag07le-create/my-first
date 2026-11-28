-- Link the logged-in worker to a payable worker row (find-or-create by user_id),
-- so work a worker submits is attributed to them and shows up in Pay.
create or replace function public.ensure_my_worker() returns uuid
  language plpgsql security definer set search_path = public as $$
declare wid uuid; p record;
begin
  select id into wid from public.workers where user_id = auth.uid() limit 1;
  if wid is not null then return wid; end if;
  select * into p from public.profiles where id = auth.uid();
  if p.id is null then return null; end if;
  insert into public.workers (workshop_id, user_id, full_name, mobile, photo_url, types, alter_no, is_active)
  values (
    coalesce(p.workshop_id, (select id from public.workshops limit 1)),
    auth.uid(),
    coalesce(nullif(p.full_name, ''), 'Worker'),
    coalesce(p.mobile, ''),
    coalesce(p.photo_url, ''),
    '{}'::work_type[],
    p.alter_no,
    true
  )
  returning id into wid;
  return wid;
end $$;
