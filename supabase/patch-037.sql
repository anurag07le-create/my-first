-- ============================================================================
-- patch-037: Split a big size across multiple jobbers (run AFTER patch-036)
--
-- One pending lot_line (stage 0) is replaced by N lines, one per jobber, each
-- with that jobber's share of the pieces and already at stitching (stage 1).
-- The original row becomes the first share; the rest are inserted. Shares must
-- add up to the original qty, so lot totals never change. Everything downstream
-- (receive, QC, trim, pack, pay) already works per line. Admin only.
--
-- The first share is an UPDATE of stage, so the sample-approval trigger
-- (patch-030) also covers a split: if it raises, the whole split rolls back.
-- ============================================================================

create or replace function public.split_lot_line(p_line_id uuid, p_shares jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_line public.lot_lines%rowtype;
  v_sum  int := 0;
  v_cnt  int := 0;
  v_jobbers int := 0;
  v_maxidx int;
  v_share jsonb;
  v_first boolean := true;
begin
  if not public.is_admin() then raise exception 'not authorized'; end if;
  select * into v_line from public.lot_lines where id = p_line_id for update;
  if not found then raise exception 'line not found'; end if;
  if v_line.stage <> 0 then raise exception 'This size is already assigned — cannot split.'; end if;

  select count(*), coalesce(sum((s->>'pieces')::int),0), count(distinct (s->>'jobber_id')::uuid)
    into v_cnt, v_sum, v_jobbers
    from jsonb_array_elements(p_shares) s;
  if v_cnt < 2 then raise exception 'Add at least two jobbers to split.'; end if;
  if v_jobbers <> v_cnt then raise exception 'Choose a different jobber for each share.'; end if;
  if v_sum <> v_line.qty then raise exception 'Shares must add up to % pieces.', v_line.qty; end if;

  select max(idx) into v_maxidx from public.lot_lines where lot_id = v_line.lot_id;

  for v_share in select value from jsonb_array_elements(p_shares) loop
    if coalesce((v_share->>'pieces')::int, 0) <= 0 then raise exception 'Each jobber must get at least 1 piece.'; end if;
    if v_first then
      update public.lot_lines
        set qty = (v_share->>'pieces')::int,
            jobber_id = (v_share->>'jobber_id')::uuid,
            stage = 1,
            ts = jsonb_set(coalesce(ts,'{}'::jsonb), '{j}', to_jsonb(now())),
            updated_at = now()
        where id = v_line.id;
      v_first := false;
    else
      v_maxidx := v_maxidx + 1;
      insert into public.lot_lines (lot_id, group_id, idx, size, qty, stage, jobber_id, ts)
      values (v_line.lot_id, v_line.group_id, v_maxidx, v_line.size,
              (v_share->>'pieces')::int, 1, (v_share->>'jobber_id')::uuid,
              jsonb_build_object('j', to_jsonb(now())));
    end if;
  end loop;
end;
$$;

grant execute on function public.split_lot_line(uuid, jsonb) to authenticated;

-- end of patch-037
