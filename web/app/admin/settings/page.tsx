'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Segmented } from '@/components/ui/Segmented';
import { Dialog } from '@/components/ui/Dialog';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconLock, IconLogout, IconChevronRight, IconGlobe, IconSettings } from '@/components/icons';
import { useAuth } from '@/components/providers/AuthProvider';
import { useWorkshop } from '@/lib/hooks/data';
import { setMaxActiveLots, setWorkshopName } from '@/lib/db/workshop';
import { setLanguage, setPin, signOut } from '@/lib/db/auth';
import { LANGS, useLocale, useT, type Lang } from '@/lib/i18n/context';

function Section({ title, icon, children }: { title: string; icon: React.ReactNode; children: React.ReactNode }) {
  return (
    <section>
      <div className="mb-2 flex items-center gap-2 px-1 text-primary">
        {icon}
        <h2 className="font-head text-sm font-bold uppercase tracking-wide text-muted">{title}</h2>
      </div>
      <Card padding="p-4 sm:p-5">{children}</Card>
    </section>
  );
}

function Row({
  icon,
  label,
  onClick,
  danger,
}: {
  icon: React.ReactNode;
  label: string;
  onClick: () => void;
  danger?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      className={`flex min-h-[56px] w-full items-center gap-3 rounded-md px-2 text-left font-semibold transition hover:bg-surface-2 ${
        danger ? 'text-danger' : 'text-ink'
      }`}
    >
      <span className={danger ? '' : 'text-primary'}>{icon}</span>
      <span className="flex-1">{label}</span>
      {!danger && <IconChevronRight size={18} className="text-muted" />}
    </button>
  );
}

export default function SettingsPage() {
  const t = useT();
  const toast = useToast();
  const router = useRouter();
  const { session } = useAuth();
  const { lang, setLang } = useLocale();
  const ws = useWorkshop();

  const [name, setName] = useState('');
  const [saving, setSaving] = useState(false);
  const [maxLots, setMaxLots] = useState('');
  const [savingMax, setSavingMax] = useState(false);
  const [pinOpen, setPinOpen] = useState(false);
  const [pin, setPinVal] = useState('');
  const [pinErr, setPinErr] = useState<string | null>(null);
  const [pinBusy, setPinBusy] = useState(false);
  const [outBusy, setOutBusy] = useState(false);

  useEffect(() => {
    if (ws.data) {
      setName(ws.data.name);
      setMaxLots(String(ws.data.maxActiveLots));
    }
  }, [ws.data]);

  const saveName = async () => {
    const v = name.trim();
    if (!v || !ws.data) {
      toast.show(t('Enter a workshop name'), { error: true });
      return;
    }
    setSaving(true);
    try {
      await setWorkshopName(ws.data.id, v);
      toast.show(t('Saved'));
      ws.reload();
    } catch (e) {
      toast.show(String((e as Error)?.message ?? e), { error: true });
    } finally {
      setSaving(false);
    }
  };

  const saveMaxLots = async () => {
    const v = Number(maxLots);
    if (!Number.isInteger(v) || v < 1 || !ws.data) {
      toast.show(t('Enter a number of 1 or more'), { error: true });
      return;
    }
    setSavingMax(true);
    try {
      await setMaxActiveLots(ws.data.id, v);
      toast.show(t('Saved'));
      ws.reload();
    } catch (e) {
      toast.show(String((e as Error)?.message ?? e), { error: true });
    } finally {
      setSavingMax(false);
    }
  };

  const changeLang = (l: string) => {
    setLang(l as Lang);
    if (session) setLanguage(l as Lang).catch((e) => toast.show(String((e as Error)?.message ?? e), { error: true }));
  };

  const closePin = () => {
    setPinOpen(false);
    setPinVal('');
    setPinErr(null);
  };

  const savePin = async () => {
    const v = pin.trim();
    if (!/^\d{6}$/.test(v)) {
      setPinErr(t('PIN must be 6 digits'));
      return;
    }
    setPinBusy(true);
    try {
      await setPin(v);
      toast.show(t('PIN changed'));
      closePin();
    } catch (e) {
      toast.show(String((e as Error)?.message ?? e), { error: true });
    } finally {
      setPinBusy(false);
    }
  };

  const doSignOut = async () => {
    setOutBusy(true);
    try {
      await signOut();
      router.replace('/login');
    } catch (e) {
      toast.show(String((e as Error)?.message ?? e), { error: true });
      setOutBusy(false);
    }
  };

  return (
    <div>
      <PageHeader title={t('Settings')} />
      <div className="mx-auto max-w-2xl space-y-5">
        <Section title={t('Workshop')} icon={<IconSettings size={18} />}>
          {ws.loading ? (
            <LoadingView />
          ) : ws.error ? (
            <ErrorView message={String(ws.error)} onRetry={ws.reload} />
          ) : !ws.data ? (
            <p className="text-muted">{t('No workshop found.')}</p>
          ) : (
            <div className="space-y-4">
              <form
                className="flex flex-col gap-3 sm:flex-row sm:items-end"
                onSubmit={(e) => {
                  e.preventDefault();
                  saveName();
                }}
              >
                <div className="flex-1">
                  <Input label={t('Workshop name')} value={name} onChange={(e) => setName(e.target.value)} />
                </div>
                <Button type="submit" busy={saving} className="sm:h-[50px]">
                  {t('Save')}
                </Button>
              </form>
              <form
                className="flex flex-col gap-3 sm:flex-row sm:items-end"
                onSubmit={(e) => {
                  e.preventDefault();
                  saveMaxLots();
                }}
              >
                <div className="flex-1">
                  <Input
                    label={t('Max lots per jobber')}
                    inputMode="numeric"
                    value={maxLots}
                    onChange={(e) => setMaxLots(e.target.value.replace(/\D/g, '').slice(0, 3))}
                  />
                </div>
                <Button type="submit" busy={savingMax} className="sm:h-[50px]">
                  {t('Save')}
                </Button>
              </form>
            </div>
          )}
        </Section>

        <Section title={t('App language')} icon={<IconGlobe size={18} />}>
          <Segmented
            value={lang}
            onChange={changeLang}
            options={LANGS.map((l) => ({ value: l.code, label: l.label }))}
          />
        </Section>

        <Section title={t('Account')} icon={<IconLock size={18} />}>
          <div className="-my-1 divide-y divide-line">
            <Row icon={<IconLock size={20} />} label={t('Change PIN')} onClick={() => setPinOpen(true)} />
            <Row
              icon={<IconLogout size={20} />}
              label={outBusy ? '…' : t('Sign out')}
              onClick={doSignOut}
              danger
            />
          </div>
        </Section>

        <p className="pt-2 text-center text-xs text-muted">My First · v1.0.0</p>
      </div>

      <Dialog
        open={pinOpen}
        onClose={closePin}
        title={t('Change PIN')}
        size="sm"
        footer={
          <div className="flex justify-end gap-2">
            <Button variant="ghost" onClick={closePin}>
              {t('Cancel')}
            </Button>
            <Button busy={pinBusy} onClick={savePin}>
              {t('Save')}
            </Button>
          </div>
        }
      >
        <Input
          label={t('New 6-digit PIN')}
          type="password"
          inputMode="numeric"
          autoComplete="new-password"
          maxLength={6}
          autoFocus
          value={pin}
          error={pinErr}
          onChange={(e) => {
            setPinVal(e.target.value.replace(/\D/g, '').slice(0, 6));
            setPinErr(null);
          }}
          onKeyDown={(e) => e.key === 'Enter' && savePin()}
        />
      </Dialog>
    </div>
  );
}
