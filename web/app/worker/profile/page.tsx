'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { useAuth } from '@/components/providers/AuthProvider';
import { useLocale, useT, LANGS, type Lang } from '@/lib/i18n/context';
import { setLanguage, setPin, signOut } from '@/lib/db/auth';
import { appRoleLabel } from '@/lib/types';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Avatar } from '@/components/ui/Avatar';
import { Segmented } from '@/components/ui/Segmented';
import { Button } from '@/components/ui/Button';
import { Dialog } from '@/components/ui/Dialog';
import { Input } from '@/components/ui/Input';
import { useToast } from '@/components/ui/Toast';
import { IconLock, IconLogout } from '@/components/icons';

export default function WorkerProfilePage() {
  const t = useT();
  const router = useRouter();
  const toast = useToast();
  const { profile, reloadProfile } = useAuth();
  const { lang, setLang } = useLocale();
  const [pinOpen, setPinOpen] = useState(false);
  const [pin, setPinVal] = useState('');
  const [pinErr, setPinErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [signingOut, setSigningOut] = useState(false);

  const changeLang = async (l: Lang) => {
    setLang(l);
    try {
      await setLanguage(l);
      await reloadProfile();
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    }
  };

  const closePin = () => {
    setPinOpen(false);
    setPinVal('');
    setPinErr(null);
  };

  const savePin = async () => {
    if (pin.length !== 6) {
      setPinErr(t('PIN must be 6 digits'));
      return;
    }
    setBusy(true);
    try {
      await setPin(pin);
      closePin();
      toast.show(t('PIN changed'));
    } catch (e: any) {
      toast.show(e?.message ?? String(e), { error: true });
    } finally {
      setBusy(false);
    }
  };

  const doSignOut = async () => {
    setSigningOut(true);
    try {
      await signOut();
    } finally {
      router.replace('/login');
    }
  };

  return (
    <div className="mx-auto w-full max-w-xl">
      <PageHeader title={t('Profile')} />
      <Card className="flex items-center gap-4">
        <Avatar path={profile?.photoUrl} name={profile?.fullName} size={64} />
        <div className="min-w-0">
          <div className="truncate font-head text-xl font-extrabold text-ink">{profile?.fullName}</div>
          <div className="text-sm text-muted">{profile?.role ? t(appRoleLabel[profile.role]) : ''}</div>
          {profile?.alterNo && <div className="text-xs text-muted">#{profile.alterNo}</div>}
        </div>
      </Card>

      <SectionTitle>{t('Language')}</SectionTitle>
      <Segmented
        className="w-full [&>*]:flex-1"
        value={lang}
        onChange={(v) => changeLang(v as Lang)}
        options={LANGS.map((l) => ({ value: l.code, label: l.label }))}
      />

      <div className="mt-8 flex flex-col gap-3">
        <Button variant="outline" size="lg" fullWidth icon={<IconLock size={20} />} onClick={() => setPinOpen(true)}>
          {t('Change PIN')}
        </Button>
        <Button variant="danger" size="lg" fullWidth busy={signingOut} icon={<IconLogout size={20} />} onClick={doSignOut}>
          {t('Sign out')}
        </Button>
      </div>

      <Dialog
        open={pinOpen}
        onClose={closePin}
        title={t('Change PIN')}
        size="sm"
        footer={
          <div className="grid grid-cols-2 gap-3">
            <Button variant="outline" size="lg" onClick={closePin} disabled={busy}>
              {t('Cancel')}
            </Button>
            <Button size="lg" busy={busy} onClick={savePin}>
              {t('Save')}
            </Button>
          </div>
        }
      >
        <Input
          label={t('New 6-digit PIN')}
          type="password"
          inputMode="numeric"
          maxLength={6}
          autoFocus
          value={pin}
          className="text-2xl tracking-[0.4em]"
          onChange={(e) => {
            setPinVal(e.target.value.replace(/\D/g, '').slice(0, 6));
            setPinErr(null);
          }}
          error={pinErr}
        />
      </Dialog>
    </div>
  );
}
