-- ============================================================================
-- patch-024: let shop-role users upload lot photos (a Factory challan now
-- carries a photo that becomes the created Factory lot's image).
-- ============================================================================
drop policy if exists s_shop_lot on storage.objects;
create policy s_shop_lot on storage.objects for all
  using (bucket_id = 'lot-photos' and (is_admin() or user_has_role('shop')))
  with check (bucket_id = 'lot-photos' and (is_admin() or user_has_role('shop')));

-- end of patch-024
