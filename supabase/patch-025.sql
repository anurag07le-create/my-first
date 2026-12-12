-- ============================================================================
-- patch-025: a challan can carry its own photo (shown on the card & PDF, for
-- outside jobs too; a Factory challan also passes it to the lot it creates).
-- ============================================================================
alter table raw_challan add column if not exists photo_url text;

-- end of patch-025
