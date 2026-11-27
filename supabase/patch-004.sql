-- Patch 004: admin-created accounts (worker or admin) with a temporary PIN and
-- forced reset on first login; mobile + photo on profiles; admin PIN reset.
-- All account creation runs in SECURITY DEFINER functions, admin-only.

alter table profiles add column if not exists photo_url text;
alter table profiles add column if not exists mobile text;
alter table profiles add column if not exists must_reset_pin boolean not null default false;

-- storage: let any signed-in user upload app photos; delete stays admin-only
drop policy if exists s_admin_write on storage.objects;
drop policy if exists s_write on storage.objects;
drop policy if exists s_update on storage.objects;
drop policy if exists s_admin_delete on storage.objects;
create policy s_write  on storage.objects for insert with check (auth.uid() is not null);
create policy s_update on storage.objects for update using (auth.uid() is not null) with check (auth.uid() is not null);
create policy s_admin_delete on storage.objects for delete using (is_admin());

-- Create a login account (admin or worker) with a temporary PIN.
create or replace function admin_create_user(
  p_email text, p_pin text, p_role app_role, p_name text, p_mobile text default null
) returns uuid
language plpgsql security definer set search_path = public, auth, extensions as $$
declare new_id uuid := gen_random_uuid();
begin
  if not is_admin() then raise exception 'Not authorized'; end if;
  if exists (select 1 from auth.users where email = lower(p_email)) then
    raise exception 'An account with this email already exists';
  end if;

  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at,
    raw_app_meta_data, raw_user_meta_data, is_sso_user, is_anonymous,
    confirmation_token, recovery_token, email_change, email_change_token_new, reauthentication_token
  ) values (
    '00000000-0000-0000-0000-000000000000', new_id, 'authenticated', 'authenticated',
    lower(p_email), crypt(p_pin, gen_salt('bf')),
    now(), now(), now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object('full_name', p_name), false, false,
    '', '', '', '', ''
  );

  insert into auth.identities (
    provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at
  ) values (
    lower(p_email), new_id,
    jsonb_build_object('sub', new_id::text, 'email', lower(p_email), 'email_verified', true),
    'email', now(), now(), now()
  );

  insert into public.profiles (id, workshop_id, full_name, role, language, status, mobile, must_reset_pin)
  values (new_id, (select id from workshops limit 1), p_name, p_role, 'en', 'active', p_mobile, true)
  on conflict (id) do update
    set role = excluded.role, status = 'active', full_name = excluded.full_name,
        mobile = excluded.mobile, must_reset_pin = true, role_requested = null;
  return new_id;
end $$;

-- Reset a user's PIN to a fresh temporary one (returns it to show the admin).
create or replace function admin_reset_pin(p_user_id uuid) returns text
language plpgsql security definer set search_path = public, auth, extensions as $$
declare temp text := lpad((floor(random()*1000000))::int::text, 6, '0');
begin
  if not is_admin() then raise exception 'Not authorized'; end if;
  update auth.users set encrypted_password = crypt(temp, gen_salt('bf')), updated_at = now()
    where id = p_user_id;
  update public.profiles set must_reset_pin = true where id = p_user_id;
  return temp;
end $$;

-- Clear the must-reset flag after a user sets their own PIN (self only).
create or replace function clear_must_reset() returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.profiles set must_reset_pin = false where id = auth.uid();
end $$;

grant execute on function admin_create_user(text, text, app_role, text, text) to authenticated;
grant execute on function admin_reset_pin(uuid) to authenticated;
grant execute on function clear_must_reset() to authenticated;
