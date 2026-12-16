-- ============================================================================
-- patch-032: sample approve/disapprove with a remark.
--   * sample_note holds the approver's reason when a sample is sent back.
--   * reject_sample now takes a remark and sets status back to pending (clearing
--     the photo) so the factory can upload a fresh sample for re-approval.
--   * approve_sample clears any old remark.
-- ============================================================================
alter table public.lots add column if not exists sample_note text;

create or replace function public.approve_sample(p_lot_id uuid)
  returns void language plpgsql security definer set search_path = public as $$
begin
  if not (is_admin() or user_has_role('sample_approver')) then raise exception 'Not authorized'; end if;
  update public.lots
     set sample_status = 'approved', sample_by = auth.uid(), sample_at = now(), sample_note = null
   where id = p_lot_id;
end $$;

create or replace function public.reject_sample(p_lot_id uuid, p_note text default null)
  returns void language plpgsql security definer set search_path = public as $$
begin
  if not (is_admin() or user_has_role('sample_approver')) then raise exception 'Not authorized'; end if;
  update public.lots
     set sample_status = 'pending', sample_by = null, sample_at = null,
         sample_photo_url = null,  -- clear it so the factory uploads a fresh sample
         sample_note = p_note
   where id = p_lot_id;
end $$;
-- end of patch-032
