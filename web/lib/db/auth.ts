import { sb } from '@/lib/supabase/client';
import { parseProfile, type AppRole, type Profile } from '@/lib/types';

/** Ported from app/lib/data/auth_repo.dart. */

/** Current signed-in auth user id, or null. */
export async function currentUid(): Promise<string | null> {
  const { data } = await sb.auth.getUser();
  return data.user?.id ?? null;
}

/** Sign in with email + 6-digit PIN (the account password). */
export async function signIn(email: string, pin: string): Promise<void> {
  const { error } = await sb.auth.signInWithPassword({ email: email.trim(), password: pin });
  if (error) throw error;
}

/**
 * Email-free self sign-up via a server function (no confirmation email), then
 * signs the new user in. They have no role until the admin approves them.
 */
export async function selfSignUp(email: string, pin: string, name: string): Promise<void> {
  const { error } = await sb.rpc('public_signup', {
    p_email: email.trim().toLowerCase(),
    p_pin: pin,
    p_name: name,
  });
  if (error) throw error;
  await signIn(email, pin);
}

/** Change the current user's PIN. */
export async function setPin(pin: string): Promise<void> {
  const { error } = await sb.auth.updateUser({ password: pin });
  if (error) throw error;
}

export async function loadProfile(): Promise<Profile | null> {
  const { data: userData } = await sb.auth.getUser();
  const id = userData.user?.id;
  if (!id) return null;
  const { data, error } = await sb.from('profiles').select('*').eq('id', id).maybeSingle();
  if (error) throw error;
  return data ? parseProfile(data) : null;
}

export async function setLanguage(lang: string): Promise<void> {
  const { data: userData } = await sb.auth.getUser();
  const id = userData.user?.id;
  if (!id) return;
  const { error } = await sb.from('profiles').update({ language: lang }).eq('id', id);
  if (error) throw error;
}

/** Worker asks for a section; admin approves (sets the real role). */
export async function requestRole(
  role: AppRole,
  opts: { fullName?: string; photoPath?: string; mobile?: string; alterNo?: string } = {},
): Promise<void> {
  const { data: userData } = await sb.auth.getUser();
  const id = userData.user?.id;
  if (!id) return;
  const upd: Record<string, any> = { role_requested: role };
  if (opts.fullName != null) upd.full_name = opts.fullName;
  if (opts.photoPath != null) upd.photo_url = opts.photoPath;
  if (opts.mobile != null) upd.mobile = opts.mobile;
  if (opts.alterNo) upd.alter_no = opts.alterNo;
  const { error } = await sb.from('profiles').update(upd).eq('id', id);
  if (error) throw error;
}

/** Admin creates a login (worker or admin) with a temporary PIN; returns new id. */
export async function adminCreateUser(args: {
  email: string;
  pin: string;
  role: AppRole;
  name: string;
  mobile?: string | null;
}): Promise<string> {
  const { data, error } = await sb.rpc('admin_create_user', {
    p_email: args.email.trim().toLowerCase(),
    p_pin: args.pin,
    p_role: args.role,
    p_name: args.name,
    p_mobile: args.mobile ?? null,
  });
  if (error) throw error;
  return `${data ?? ''}`;
}

/** Admin resets a user's PIN to a fresh temporary one (returned to show). */
export async function adminResetPin(userId: string): Promise<string> {
  const { data, error } = await sb.rpc('admin_reset_pin', { p_user_id: userId });
  if (error) throw error;
  return `${data ?? ''}`;
}

/** Clear the must-reset flag after the user sets their own PIN. */
export async function clearMustReset(): Promise<void> {
  const { error } = await sb.rpc('clear_must_reset');
  if (error) throw error;
}

export async function signOut(): Promise<void> {
  await sb.auth.signOut();
}
