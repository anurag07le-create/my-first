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
  /**
   * true until the first auth resolution AND, when a user is signed in, the first
   * profile resolution for that user. Also true again while a different user's
   * profile loads. So `!loading && session && !profile` really means "no profile".
   */
  loading: boolean;
  /** true while a profile is being loaded for a newly known user id. */
  profileLoading: boolean;
  /** Set when the profile query FAILED (distinct from "no profile row"). */
  error: string | null;
  reloadProfile: () => Promise<void>;
}

const Ctx = createContext<AuthCtx | null>(null);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<Profile | null>(null);
  const [loading, setLoading] = useState(true);
  const [profileLoading, setProfileLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // undefined = auth not resolved yet; null = signed out; string = user id.
  const lastUserId = useRef<string | null | undefined>(undefined);
  // user id whose saved language has already been applied to the UI.
  const langSyncedFor = useRef<string | null>(null);
  const { setLang, lang } = useLocale();
  const langRef = useRef(lang);
  langRef.current = lang;
  const setLangRef = useRef(setLang);
  setLangRef.current = setLang;

  const refresh = async () => {
    try {
      const p = await loadProfile();
      setProfile(p);
      setError(null);
      // Sync UI language from the saved profile once per user (not on every
      // reload, which would undo a language the user just changed).
      if (p && langSyncedFor.current !== p.id) {
        langSyncedFor.current = p.id;
        if (p.language && ['en', 'hi', 'gu'].includes(p.language) && p.language !== langRef.current) {
          setLangRef.current(p.language as Lang);
        }
      }
    } catch (e: any) {
      // Keep any previous profile; surface the failure instead of "no profile".
      setError(e?.message ?? 'Could not load your profile.');
    }
  };
  const refreshRef = useRef(refresh);
  refreshRef.current = refresh;

  useEffect(() => {
    let alive = true;

    const apply = (sess: Session | null) => {
      if (!alive) return;
      setSession(sess);
      const id = sess?.user.id ?? null;
      // Only reload the profile when the signed-in user actually changes, not on
      // hourly token refresh (mirrors providers.dart).
      if (lastUserId.current === id) return;
      lastUserId.current = id;
      if (!id) {
        setProfile(null);
        setError(null);
        setProfileLoading(false);
        setLoading(false);
        return;
      }
      // Hold consumers in "loading" until this user's profile resolves so the
      // gate never sees session + null profile and routes to /onboarding.
      setProfile(null);
      setError(null);
      setProfileLoading(true);
      setLoading(true);
      // Deferred: calling supabase from inside onAuthStateChange can deadlock gotrue.
      setTimeout(async () => {
        await refreshRef.current();
        if (alive && lastUserId.current === id) {
          setProfileLoading(false);
          setLoading(false);
        }
      }, 0);
    };

    sb.auth.getSession().then(({ data }) => apply(data.session));

    const {
      data: { subscription },
    } = sb.auth.onAuthStateChange((_event, newSession) => apply(newSession));

    return () => {
      alive = false;
      subscription.unsubscribe();
    };
  }, []); // eslint-disable-line

  return (
    <Ctx.Provider value={{ session, profile, loading, profileLoading, error, reloadProfile: refresh }}>
      {children}
    </Ctx.Provider>
  );
}

export function useAuth(): AuthCtx {
  const c = useContext(Ctx);
  if (!c) throw new Error('useAuth must be used within AuthProvider');
  return c;
}
