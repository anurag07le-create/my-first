-- ============================================================================
-- patch-036: Configurable lots-per-jobber limit (run AFTER patch-035)
--
-- The number of active lots one worker may hold was hardcoded to 2. It is now
-- an admin setting on the workshop (Settings > Workshop). No policy changes:
-- signed-in users can already read workshops and only admin can update them.
-- ============================================================================

alter table public.workshops add column if not exists max_active_lots int not null default 2;

-- end of patch-036
