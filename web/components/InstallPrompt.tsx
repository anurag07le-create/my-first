'use client';

import { useEffect, useState } from 'react';
import { useT } from '@/lib/i18n/context';
import { IconShirt, IconClose, IconDownload } from '@/components/icons';

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
}

const DISMISS_KEY = 'mf_install_dismissed';

/**
 * Shows an "Install app" banner when Chrome/Edge (desktop or mobile) reports the
 * PWA is installable (fires `beforeinstallprompt`). Clicking Install triggers the
 * browser's native install flow. Hidden once installed or dismissed.
 */
export function InstallPrompt() {
  const t = useT();
  const [deferred, setDeferred] = useState<BeforeInstallPromptEvent | null>(null);
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    // Already installed / running standalone → never show.
    const standalone =
      window.matchMedia('(display-mode: standalone)').matches ||
      // @ts-expect-error iOS Safari
      window.navigator.standalone === true;
    if (standalone) return;
    try {
      if (localStorage.getItem(DISMISS_KEY) === '1') return;
    } catch {
      /* private mode / blocked storage */
    }

    const onPrompt = (e: Event) => {
      e.preventDefault();
      setDeferred(e as BeforeInstallPromptEvent);
      setVisible(true);
    };
    const onInstalled = () => {
      setVisible(false);
      setDeferred(null);
    };
    window.addEventListener('beforeinstallprompt', onPrompt);
    window.addEventListener('appinstalled', onInstalled);
    return () => {
      window.removeEventListener('beforeinstallprompt', onPrompt);
      window.removeEventListener('appinstalled', onInstalled);
    };
  }, []);

  const install = async () => {
    if (!deferred) return;
    await deferred.prompt();
    await deferred.userChoice.catch(() => {});
    setVisible(false);
    setDeferred(null);
  };

  const dismiss = () => {
    setVisible(false);
    try {
      localStorage.setItem(DISMISS_KEY, '1');
    } catch {}
  };

  if (!visible) return null;

  return (
    <div className="fixed inset-x-0 bottom-0 z-[90] flex justify-center p-4 lg:inset-x-auto lg:bottom-6 lg:right-6 lg:justify-end">
      <div className="pointer-events-auto flex w-full max-w-sm items-center gap-3 rounded-xl border border-line bg-surface p-3 shadow-soft-lg animate-fade-in">
        <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-[12px] bg-brand-gradient">
          <IconShirt size={22} className="text-white" />
        </div>
        <div className="min-w-0 flex-1">
          <p className="font-head text-sm font-bold text-ink">{t('Install My First')}</p>
          <p className="truncate text-xs text-muted">{t('Add it to your desktop for quick access.')}</p>
        </div>
        <button
          onClick={install}
          className="inline-flex shrink-0 items-center gap-1.5 rounded-md bg-primary px-3 py-2 text-sm font-bold text-white transition hover:bg-primary-deep"
        >
          <IconDownload size={16} />
          {t('Install')}
        </button>
        <button onClick={dismiss} className="shrink-0 rounded-md p-1 text-muted hover:text-ink" aria-label={t('Close')}>
          <IconClose size={18} />
        </button>
      </div>
    </div>
  );
}
