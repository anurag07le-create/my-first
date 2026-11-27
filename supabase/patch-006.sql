-- Patch 006: email-free self sign-up.
-- Creates a confirmed account directly (no confirmation email => no rate limit).
-- The new account has NO role yet (pending) — the admin still approves access.
create or replace function public_signup(p_email text, p_pin text, p_name text)
returns uuid
language plpgsql security definer set search_path = public, auth, extensions as $$
declare new_id uuid := gen_random_uuid();
begin
  if length(coalesce(p_pin, '')) < 6 then raise exception 'PIN must be 6 digits'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'Name is required'; end if;
  if p_email !~ '^[^@]+@[^@]+\.[^@]+$' then raise exception 'Enter a valid email'; end if;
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
  insert into public.profiles (id, workshop_id, full_name, status)
  values (new_id, (select id from workshops limit 1), p_name, 'pending')
  on conflict (id) do update set full_name = excluded.full_name;
  return new_id;
end $$;

grant execute on function public_signup(text, text, text) to anon, authenticated;
