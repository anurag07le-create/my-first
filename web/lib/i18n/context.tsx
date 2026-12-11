'use client';

import { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { translations } from './translations';

export type Lang = 'en' | 'hi' | 'gu';
export const LANGS: { code: Lang; label: string }[] = [
  { code: 'en', label: 'English' },
  { code: 'hi', label: 'हिंदी' },
  { code: 'gu', label: 'ગુજરાતી' },
];

interface LocaleCtx {
  lang: Lang;
  setLang: (l: Lang) => void;
  t: (en: string) => string;
}

const Ctx = createContext<LocaleCtx | null>(null);
const STORAGE_KEY = 'mf_lang';

export function LocaleProvider({ children }: { children: React.ReactNode }) {
  const [lang, setLangState] = useState<Lang>('en');

  useEffect(() => {
    let saved: Lang | null = null;
    try {
      saved = localStorage.getItem(STORAGE_KEY) as Lang | null;
    } catch {
      /* private mode / blocked storage */
    }
    if (saved && ['en', 'hi', 'gu'].includes(saved)) setLangState(saved);
  }, []);

  const setLang = (l: Lang) => {
    setLangState(l);
    if (typeof window !== 'undefined') {
      try {
        localStorage.setItem(STORAGE_KEY, l);
      } catch {
        /* private mode / blocked storage */
      }
      document.documentElement.lang = l;
    }
  };

  const t = (en: string): string => {
    if (lang === 'en') return en;
    return translations[lang]?.[en] ?? en;
  };

  return <Ctx.Provider value={{ lang, setLang, t }}>{children}</Ctx.Provider>;
}

export function useLocale(): LocaleCtx {
  const c = useContext(Ctx);
  if (!c) throw new Error('useLocale must be used within LocaleProvider');
  return c;
}

/** Convenience: const t = useT(); t('Save') */
export function useT(): (en: string) => string {
  return useLocale().t;
}
