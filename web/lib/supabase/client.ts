'use client';

import { createBrowserClient } from '@supabase/ssr';
import { SUPABASE_ANON_KEY, SUPABASE_URL } from '@/lib/env';

/**
 * Browser Supabase client (cookie-backed session via @supabase/ssr). A single
 * instance is reused across the app, like the Flutter `sb` singleton.
 */
let _client: ReturnType<typeof createBrowserClient> | null = null;

export function supabaseBrowser() {
  if (_client) return _client;
  _client = createBrowserClient(SUPABASE_URL, SUPABASE_ANON_KEY);
  return _client;
}

/** Shortcut used everywhere, mirroring the Flutter `sb` getter. */
export const sb = supabaseBrowser();
