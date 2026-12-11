/**
 * Public config. The anon (publishable) key is safe in the client. Falls back to
 * the project defaults so `npm run dev` works out of the box, mirroring the
 * Flutter app's app/lib/core/env.dart.
 */
export const SUPABASE_URL =
  process.env.NEXT_PUBLIC_SUPABASE_URL ?? 'https://idbqhzvezfqzgiusfrdl.supabase.co';

export const SUPABASE_ANON_KEY =
  process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ??
  'sb_publishable_-vWJLsypMSzq9IcJml-63A_gh-11l0I';
