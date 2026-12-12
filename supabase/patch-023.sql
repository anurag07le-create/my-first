-- ============================================================================
-- patch-023: Shop challan v2 — auto challan-number series, closed tracking,
-- and a link from a shop challan to the Factory lot it creates.
-- ============================================================================

-- next challan number to assign (admin sets the starting value in Shop settings)
alter table shop_settings add column if not exists challan_next int not null default 1;

-- a challan is "closed" once goods are received (outside) or it became a factory lot
alter table raw_challan add column if not exists closed boolean not null default false;

-- the Factory lot this challan created (factory jobs / received goods flow into
-- the stitching side), so we never create it twice
alter table raw_challan add column if not exists lot_id uuid references lots(id) on delete set null;

-- atomically take the next challan number for the workshop and bump the counter
create or replace function public.next_challan_no(p_ws uuid)
  returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update shop_settings set challan_next = challan_next + 1
   where workshop_id = p_ws
   returning challan_next - 1 into n;
  if n is null then
    insert into shop_settings (workshop_id, challan_next) values (p_ws, 2)
      on conflict (workshop_id) do update set challan_next = shop_settings.challan_next + 1
      returning challan_next - 1 into n;
  end if;
  return n;
end $$;

-- end of patch-023
