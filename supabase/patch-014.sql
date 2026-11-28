-- Alter number: a unique employee identification number on each worker,
-- used to identify who cut/created a lot.
alter table public.workers add column if not exists alter_no text;
