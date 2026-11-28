'use client';

import { useLocale, useT, LANGS, type Lang } from '@/lib/i18n/context';
import { setLanguage } from '@/lib/db/auth';
import { useAuth } from '@/components/providers/AuthProvider';
import { IconGlobe } from '@/components/icons';

/** Switches UI language and persists it to the profile. */
export function LanguageSwitcher({ compact }: { compact?: boolean }) {
  const t = useT();
  const { lang, setLang } = useLocale();
  const { session } = useAuth();

  const change = (l: Lang) => {
    setLang(l);
    if (session) setLanguage(l).catch(() => {});
  };

  return (
    <div className="inline-flex items-center gap-2">
      {!compact && <IconGlobe size={18} className="text-muted" />}
      <div role="group" aria-label={t('App language')} className="inline-flex rounded-md bg-field p-0.5">
        {LANGS.map((l) => (
          <button
            key={l.code}
            onClick={() => change(l.code)}
            aria-label={`${t('App language')}: ${l.label}`}
            aria-pressed={lang === l.code}
            className={`inline-flex min-h-[36px] items-center justify-center rounded-[8px] px-2.5 py-1 text-xs font-bold transition max-lg:min-h-[44px] max-lg:min-w-[44px] ${
              lang === l.code ? 'bg-surface text-primary shadow-sm' : 'text-muted hover:text-ink'
            }`}
          >
            {l.label}
          </button>
        ))}
      </div>
    </div>
  );
}
