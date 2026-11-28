'use client';

import { useState } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { ChipGroup } from '@/components/ui/Segmented';
import { useToast } from '@/components/ui/Toast';
import { useT } from '@/lib/i18n/context';
import { adminCreateUser } from '@/lib/db/auth';
import { sb } from '@/lib/supabase/client';
import { APP_ROLES, appRoleLabel, type AppRole } from '@/lib/types';

/** Mirrors _AddLoginDialog in team_screen.dart (multi-select access, 6-digit temp PIN). */
export function AddLoginDialog({
  open,
  onClose,
  onCreated,
}: {
  open: boolean;
  onClose: () => void;
  onCreated: (name: string, tempPin: string) => void;
}) {
  const t = useT();
  const toast = useToast();
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [mobile, setMobile] = useState('');
  const [roles, setRoles] = useState<AppRole[]>([]);
  const [busy, setBusy] = useState(false);

  const reset = () => {
    setName('');
    setEmail('');
    setMobile('');
    setRoles([]);
  };

  const toggle = (v: string) =>
    setRoles((r) => (r.includes(v as AppRole) ? r.filter((x) => x !== v) : [...r, v as AppRole]));

  const submit = async () => {
    const n = name.trim();
    const e = email.trim();
    const m = mobile.trim();
    if (!n) return toast.show(t('Enter a name'), { error: true });
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e)) return toast.show(t('Enter a valid email'), { error: true });
    if (roles.length === 0) return toast.show(t('Choose a role'), { error: true });
    const tempPin = String(100000 + Math.floor(Math.random() * 900000));
    setBusy(true);
    try {
      const primary: AppRole = roles.includes('admin') ? 'admin' : roles[0];
      const id = await adminCreateUser({ email: e, pin: tempPin, role: primary, name: n, mobile: m || null });
      if (roles.length > 1 && id) {
        // admin_set_roles is not in the ported auth repo; same RPC the mobile app calls.
        const { error } = await sb.rpc('admin_set_roles', { p_user_id: id, p_roles: roles });
        if (error) throw error;
      }
      reset();
      onCreated(n, tempPin);
    } catch (err: any) {
      toast.show(err?.message ?? `${err}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const close = () => {
    if (busy) return;
    onClose();
  };

  return (
    <Dialog
      open={open}
      onClose={close}
      title={t('Add a login')}
      footer={
        <div className="flex justify-end gap-2">
          <Button variant="outline" size="sm" onClick={close} disabled={busy}>
            {t('Cancel')}
          </Button>
          <Button size="sm" busy={busy} onClick={submit}>
            {t('Create')}
          </Button>
        </div>
      }
    >
      <div className="space-y-3">
        <Input label={t('Name')} value={name} onChange={(e) => setName(e.target.value)} autoComplete="off" />
        <Input
          label={t('Email')}
          type="email"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          autoComplete="off"
          autoCapitalize="none"
        />
        <Input
          label={t('Mobile (optional)')}
          type="tel"
          inputMode="tel"
          value={mobile}
          onChange={(e) => setMobile(e.target.value)}
        />
        <div>
          <p className="mb-1.5 text-sm font-semibold text-ink">{t('Access (pick one or more)')}</p>
          <ChipGroup
            selected={roles}
            onToggle={toggle}
            options={APP_ROLES.map((r) => ({ value: r, label: t(appRoleLabel[r]) }))}
          />
        </div>
      </div>
    </Dialog>
  );
}
