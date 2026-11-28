'use client';

import { useCallback, useEffect, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { ChipGroup } from '@/components/ui/Segmented';
import { Dialog, ConfirmDialog } from '@/components/ui/Dialog';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { Avatar } from '@/components/ui/Avatar';
import { useToast } from '@/components/ui/Toast';
import { IconPlus } from '@/components/icons';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { sb } from '@/lib/supabase/client';
import { adminResetPin } from '@/lib/db/auth';
import { APP_ROLES, appRoleFromDb, appRoleLabel, type AppRole } from '@/lib/types';
import { AddLoginDialog } from './AddLoginDialog';

type Row = Record<string, any>;

function nameOf(p: Row): string {
  const n = (p.full_name ?? '').toString().trim();
  if (n) return n;
  const id = `${p.id}`;
  return `Unnamed (${id.length > 6 ? id.slice(0, 6) : id})`;
}

function rolesOf(p: Row): AppRole[] {
  const list = Array.isArray(p.roles)
    ? (p.roles.map((e: any) => appRoleFromDb(`${e}`)).filter(Boolean) as AppRole[])
    : [];
  if (list.length) return list;
  const r = appRoleFromDb(p.role);
  return r ? [r] : [];
}

export default function LoginsPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const [pending, setPending] = useState<Row[]>([]);
  const [approved, setApproved] = useState<Row[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const [addOpen, setAddOpen] = useState(false);
  const [created, setCreated] = useState<{ name: string; pin: string } | null>(null);
  const [pinResult, setPinResult] = useState<{ name: string; pin: string } | null>(null);
  const [removeFor, setRemoveFor] = useState<Row | null>(null);
  const [rolesFor, setRolesFor] = useState<Row | null>(null);
  const [rolesSel, setRolesSel] = useState<AppRole[]>([]);
  const [pinUser, setPinUser] = useState('');

  const load = useCallback(async () => {
    setError(null);
    try {
      const pend = await sb.from('profiles').select('*').not('role_requested', 'is', null).filter('role', 'is', null);
      if (pend.error) throw pend.error;
      const appr = await sb.from('profiles').select('*').not('role', 'is', null);
      if (appr.error) throw appr.error;
      setPending((pend.data ?? []) as Row[]);
      setApproved(((appr.data ?? []) as Row[]).filter((p) => p.status !== 'removed'));
    } catch (e: any) {
      setError(e?.message ?? `${e}`);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const run = async (action: () => Promise<void>, okMsg: string) => {
    setBusy(true);
    try {
      await action();
      toast.show(okMsg);
      await load();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const approve = (p: Row) =>
    run(async () => {
      const r = appRoleFromDb(p.role_requested);
      const { error } = await sb.rpc('admin_set_roles', { p_user_id: p.id, p_roles: r ? [r] : [] });
      if (error) throw error;
    }, t('Approved'));

  const decline = (p: Row) =>
    run(async () => {
      const { error } = await sb.from('profiles').update({ role_requested: null }).eq('id', p.id);
      if (error) throw error;
    }, t('Declined'));

  const remove = async () => {
    const p = removeFor;
    if (!p) return;
    await run(async () => {
      const { error } = await sb.from('profiles').update({ role: null, status: 'removed' }).eq('id', p.id);
      if (error) throw error;
    }, t('Removed'));
    setRemoveFor(null);
  };

  const saveRoles = async () => {
    const p = rolesFor;
    if (!p) return;
    await run(async () => {
      const { error } = await sb.rpc('admin_set_roles', { p_user_id: p.id, p_roles: rolesSel });
      if (error) throw error;
    }, t('Saved'));
    setRolesFor(null);
  };

  const resetFor = async (p: Row) => {
    setBusy(true);
    try {
      const pin = await adminResetPin(`${p.id}`);
      setPinResult({ name: nameOf(p), pin });
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const resetById = async () => {
    const id = pinUser.trim();
    if (!id) return toast.show(t("Enter the worker's user id"), { error: true });
    setBusy(true);
    try {
      const pin = await adminResetPin(id);
      if (pin) toast.show(`${t('Temporary PIN')}: ${pin}`);
      else toast.show(t('PIN reset'));
      setPinUser('');
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  if (loading) return <LoadingView />;
  if (error) return <ErrorView message={error} onRetry={load} />;

  return (
    <div className="mx-auto max-w-5xl pb-10">
      <PageHeader
        title={t('Logins & access')}
        actions={
          <>
            <Button variant="outline" size="sm" onClick={load} disabled={busy}>
              {t('Refresh')}
            </Button>
            <Button variant="gradient" size="sm" icon={<IconPlus size={18} />} onClick={() => setAddOpen(true)} disabled={busy}>
              {t('Add a login')}
            </Button>
          </>
        }
      />

      <SectionTitle>{t('Waiting for approval')}</SectionTitle>
      {pending.length === 0 ? (
        <p className="mb-6 text-sm text-muted">{t('No requests right now.')}</p>
      ) : (
        <div className="mb-6 grid gap-3 md:grid-cols-2">
          {pending.map((p) => {
            const req = appRoleFromDb(p.role_requested);
            return (
              <Card key={p.id}>
                <div className="flex items-start gap-3">
                  <Avatar path={p.photo_url} name={nameOf(p)} size={48} />
                  <div className="min-w-0 flex-1">
                    <p className="truncate font-bold text-ink">{nameOf(p)}</p>
                    <p className="text-sm text-muted">
                      {t('Wants')}: {req ? t(appRoleLabel[req]) : p.role_requested}
                    </p>
                    {p.mobile && <p className="text-sm text-muted">{p.mobile}</p>}
                    {p.alter_no && (
                      <p className="text-xs font-bold text-primary">
                        {t('Alter number')}: {p.alter_no}
                      </p>
                    )}
                  </div>
                </div>
                <div className="mt-3 grid grid-cols-2 gap-2">
                  <Button size="sm" onClick={() => approve(p)} disabled={busy}>
                    {t('Approve')}
                  </Button>
                  <Button size="sm" variant="outline" onClick={() => decline(p)} disabled={busy}>
                    {t('Decline')}
                  </Button>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      <SectionTitle>{t('Approved logins')}</SectionTitle>
      {approved.length === 0 ? (
        <p className="mb-6 text-sm text-muted">{t('No approved logins.')}</p>
      ) : (
        <div className="mb-6 grid gap-3 md:grid-cols-2">
          {approved.map((p) => {
            const rs = rolesOf(p);
            const label = rs.length ? rs.map((r) => t(appRoleLabel[r])).join(' · ') : `${p.role ?? ''}`;
            const isSelf = p.id === profile?.id;
            return (
              <Card key={p.id}>
                <div className="flex items-start gap-3">
                  <Avatar path={p.photo_url} name={nameOf(p)} size={44} />
                  <div className="min-w-0 flex-1">
                    <p className="truncate font-bold text-ink">{nameOf(p)}</p>
                    <p className="text-sm text-muted">{label}</p>
                    {p.mobile && <p className="text-sm text-muted">{p.mobile}</p>}
                    {p.alter_no && (
                      <p className="text-xs font-bold text-primary">
                        {t('Alter number')}: {p.alter_no}
                      </p>
                    )}
                    <p className="mt-1 select-all break-all text-xs text-muted">ID: {p.id}</p>
                  </div>
                </div>
                {!isSelf && (
                  <div className="mt-3 flex flex-wrap gap-2">
                    <Button
                      size="sm"
                      variant="outline"
                      disabled={busy}
                      onClick={() => {
                        setRolesSel(rolesOf(p));
                        setRolesFor(p);
                      }}
                    >
                      {t('Access')}
                    </Button>
                    <Button size="sm" variant="outline" disabled={busy} onClick={() => resetFor(p)}>
                      {t('Reset PIN')}
                    </Button>
                    <Button size="sm" variant="ghost" className="text-danger hover:bg-danger/10" disabled={busy} onClick={() => setRemoveFor(p)}>
                      {t('Remove')}
                    </Button>
                  </div>
                )}
              </Card>
            );
          })}
        </div>
      )}

      <SectionTitle>{t("Reset a worker's PIN")}</SectionTitle>
      <Card>
        <p className="mb-3 text-sm text-muted">
          {t("Paste the worker's user id (shown above). A temporary PIN is created for them.")}
        </p>
        <div className="flex flex-col gap-2 sm:flex-row sm:items-end">
          <div className="flex-1">
            <Input label={t('Worker user id')} value={pinUser} onChange={(e) => setPinUser(e.target.value)} />
          </div>
          <Button variant="outline" onClick={resetById} disabled={busy}>
            {t('Reset PIN')}
          </Button>
        </div>
      </Card>

      <AddLoginDialog
        open={addOpen}
        onClose={() => setAddOpen(false)}
        onCreated={(name, pin) => {
          setAddOpen(false);
          setCreated({ name, pin });
          load();
        }}
      />

      <Dialog
        open={!!created}
        onClose={() => setCreated(null)}
        title={t('Account created')}
        size="sm"
        footer={
          <div className="flex justify-end">
            <Button size="sm" onClick={() => setCreated(null)}>
              {t('Close')}
            </Button>
          </div>
        }
      >
        {created && (
          <div className="space-y-3 text-ink">
            <p>Account created for {created.name}.</p>
            <PinBox pin={created.pin} label={t('Temporary PIN')} />
            <p className="text-sm text-muted">Share it — they'll set their own PIN on first login.</p>
          </div>
        )}
      </Dialog>

      <Dialog
        open={!!pinResult}
        onClose={() => setPinResult(null)}
        title={t('PIN reset')}
        size="sm"
        footer={
          <div className="flex justify-end">
            <Button size="sm" onClick={() => setPinResult(null)}>
              {t('Close')}
            </Button>
          </div>
        }
      >
        {pinResult && (
          <div className="space-y-3 text-ink">
            {pinResult.pin ? (
              <>
                <p>Temporary PIN for {pinResult.name}:</p>
                <PinBox pin={pinResult.pin} label={t('Temporary PIN')} />
                <p className="text-sm text-muted">Share it — they'll set their own PIN on next login.</p>
              </>
            ) : (
              <p>PIN reset for {pinResult.name}.</p>
            )}
          </div>
        )}
      </Dialog>

      <Dialog
        open={!!rolesFor}
        onClose={() => setRolesFor(null)}
        title={t('Access')}
        footer={
          <div className="flex justify-end gap-2">
            <Button variant="outline" size="sm" onClick={() => setRolesFor(null)}>
              {t('Cancel')}
            </Button>
            <Button size="sm" busy={busy} onClick={saveRoles}>
              {t('Save')}
            </Button>
          </div>
        }
      >
        {rolesFor && (
          <div className="space-y-3">
            <p className="font-bold text-ink">{nameOf(rolesFor)}</p>
            <p className="text-sm text-muted">{t('Give this person one or more accesses.')}</p>
            <ChipGroup
              selected={rolesSel}
              onToggle={(v) =>
                setRolesSel((s) => (s.includes(v as AppRole) ? s.filter((x) => x !== v) : [...s, v as AppRole]))
              }
              options={APP_ROLES.map((r) => ({ value: r, label: t(appRoleLabel[r]) }))}
            />
          </div>
        )}
      </Dialog>

      <ConfirmDialog
        open={!!removeFor}
        onClose={() => setRemoveFor(null)}
        onConfirm={remove}
        title={t('Remove login?')}
        message={removeFor ? `${nameOf(removeFor)} will no longer be able to use the app.` : undefined}
        confirmLabel={t('Remove')}
        danger
        busy={busy}
      />
    </div>
  );
}

function PinBox({ pin, label }: { pin: string; label: string }) {
  return (
    <div className="rounded-lg bg-primary/10 px-4 py-3 text-center">
      <p className="text-xs font-semibold uppercase tracking-wide text-muted">{label}</p>
      <p className="select-all font-head text-3xl font-extrabold tracking-[0.3em] text-primary">{pin}</p>
    </div>
  );
}
