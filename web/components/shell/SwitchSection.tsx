'use client';

import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { canFactory, canShop } from '@/lib/types';
import { useT } from '@/lib/i18n/context';
import { Tooltip } from '@/components/ui/Tooltip';

function SwapIcon({ size = 18 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" aria-hidden>
      <path d="M8 3 4 7l4 4" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
      <path d="M4 7h12" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
      <path d="m16 21 4-4-4-4" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
      <path d="M20 17H8" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}

/** "Switch section" control — shown only when the person can use both sides. */
export function SwitchSection({ compact }: { compact?: boolean }) {
  const t = useT();
  const router = useRouter();
  const { profile } = useAuth();
  if (!(canShop(profile) && canFactory(profile))) return null;

  if (compact) {
    return (
      <Tooltip label={t('Switch section')} side="bottom">
        <button
          onClick={() => router.push('/choose')}
          aria-label={t('Switch section')}
          className="inline-flex h-10 w-10 items-center justify-center rounded-md text-ink-2 transition hover:bg-surface-2 hover:text-ink"
        >
          <SwapIcon size={19} />
        </button>
      </Tooltip>
    );
  }
  return (
    <button
      onClick={() => router.push('/choose')}
      className="inline-flex items-center gap-2 rounded-md border border-line px-3 py-2 font-head text-sm font-semibold text-ink-2 transition hover:bg-surface-2 hover:text-ink"
    >
      <SwapIcon size={18} />
      {t('Switch section')}
    </button>
  );
}
