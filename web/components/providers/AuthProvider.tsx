'use client';

import { createContext, useContext, useEffect, useRef, useState } from 'react';
import type { Session } from '@supabase/supabase-js';
import { sb } from '@/lib/supabase/client';
import { loadProfile } from '@/lib/db/auth';
import { useLocale, type Lang } from '@/lib/i18n/context';
import type { Profile } from '@/lib/types';

interface AuthCtx {
  session: Session | null;
  profile: Profile | null;
  loading: boolean; // true until the first auth + profile resolution
  reloadProfile: () => Promise<void>;
}

const Ctx = createContext<AuthCtx | null>(null);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<Profile | null>(null);
  const [loading, setLoading] = useState(true);
  const lastUserId = useRef<string | null>(null);
  const { setLang, lang } = useLocale();
  const langRef = useRef(lang);
  langRef.current = lang;

  const refresh = async () => {
    const p = await loadProfile();
    setProfile(p);
    // Sync UI language from the saved profile once per user.
    if (p?.language && ['en', 'hi', 'gu'].includes(p.language) && p.language !== langRef.current) {
      setLang(p.language as Lang);
    }
  };

  useEffect(() => {
    let alive = true;

    sb.auth.getSession().then(async ({ data }) => {
      if (!alive) return;
      setSession(data.session);
      lastUserId.current = data.session?.user.id ?? null;
      if (data.session) await refresh();
      if (alive) setLoading(false);
    });

    const {
      data: { subscription },
    } = sb.auth.onAuthStateChange(async (_event, newSession) => {
      if (!alive) return;
      setSession(newSession);
      const newId = newSession?.user.id ?? null;
      // Only reload the profile when the signed-in user actually changes, not on
      // hourly token refresh (mirrors providers.dart).
      if (newId !== lastUserId.current) {
        lastUserId.current = newId;
        if (newId) {
          await refresh();
        } else {
          setProfile(null);
        }
      }
    });

    return () => {
      alive = false;
      subscription.unsubscribe();
    };
  }, []); // eslint-disable-line

  return (
    <Ctx.Provider value={{ session, profile, loading, reloadProfile: refresh }}>
      {children}
    </Ctx.Provider>
  );
}

export function useAuth(): AuthCtx {
  const c = useContext(Ctx);
  if (!c) throw new Error('useAuth must be used within AuthProvider');
  return c;
}
