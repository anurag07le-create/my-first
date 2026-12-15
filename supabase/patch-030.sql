-- ============================================================================
-- patch-030: sample-approval flow + viewer read access (run AFTER patch-029)
--
--   * A Factory challan can require a sample. The lot is still created, but it
--     cannot enter Stitching until the sample photo is uploaded (cutting/admin)
--     and approved (sample_approver/admin).
--   * viewer role gets read-only SELECT on the shop tables (factory lots are
--     already readable by any signed-in user; money stays admin-only).
-- ============================================================================

-- 1) sample state on the lot + a flag on the challan ----------------------
alter table public.lots add column if not exists sample_required  boolean not null default false;
alter table public.lots add column if not exists sample_status    text    not null default 'none'; -- none | pending | approved
alter table public.lots add column if not exists sample_photo_url text;
alter table public.lots add column if not exists sample_by        uuid references auth.users(id);
alter table public.lots add column if not exists sample_at        timestamptz;
alter table public.raw_challan add column if not exists sample_required boolean not null default false;

-- 2) upload the sample photo (cutting/admin) ------------------------------
create or replace function public.set_sample_photo(p_lot_id uuid, p_url text)
  returns void language plpgsql security definer set search_path = public as $$
begin
  if not (is_admin() or user_has_role('cutting') or user_has_role('sample_approver')) then
    raise exception 'Not authorized';
  end if;
  update public.lots
     set sample_photo_url = p_url,
         sample_status = case when sample_status = 'approved' then 'approved' else 'pending' end
   where id = p_lot_id;
end $$;

-- 3) approve / reject the sample (sample_approver/admin) ------------------
create or replace function public.approve_sample(p_lot_id uuid)
  returns void language plpgsql security definer set search_path = public as $$
begin
  if not (is_admin() or user_has_role('sample_approver')) then raise exception 'Not authorized'; end if;
  update public.lots set sample_status = 'approved', sample_by = auth.uid(), sample_at = now() where id = p_lot_id;
end $$;

create or replace function public.reject_sample(p_lot_id uuid)
  returns void language plpgsql security definer set search_path = public as $$
begin
  if not (is_admin() or user_has_role('sample_approver')) then raise exception 'Not authorized'; end if;
  update public.lots set sample_status = 'pending', sample_by = null, sample_at = null where id = p_lot_id;
end $$;

-- 4) block entering Stitching (stage 0 -> 1) until the sample is approved --
create or replace function public.block_stitch_without_sample()
  returns trigger language plpgsql security definer set search_path = public as $$
declare req boolean; st text;
begin
  if new.stage >= 1 and old.stage = 0 then
    select sample_required, sample_status into req, st from public.lots where id = new.lot_id;
    if coalesce(req, false) and coalesce(st, 'none') <> 'approved' then
      raise exception 'Sample approval is pending for this lot — it cannot enter stitching yet.';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists trg_block_stitch on public.lot_lines;
create trigger trg_block_stitch before update of stage on public.lot_lines
  for each row execute function public.block_stitch_without_sample();

-- 5) viewer: read-only SELECT on the shop tables --------------------------
do $$
declare t text;
begin
  foreach t in array array['fabric_types','raw_jobbers','raw_inward','raw_lots',
                            'raw_challan','raw_challan_line','shop_settings']
  loop
    execute format('drop policy if exists p_%s_view on public.%I', t, t);
    execute format('create policy p_%s_view on public.%I for select using (user_has_role(''viewer''))', t, t);
  end loop;
end $$;

-- end of patch-030
