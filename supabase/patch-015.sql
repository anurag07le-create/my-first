-- Capture the worker's alter number (unique employee ID) during self-onboarding.
alter table public.profiles add column if not exists alter_no text;
