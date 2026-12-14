'use client';

import { useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { ConfirmDialog } from '@/components/ui/Dialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconTeam, IconTrash, IconPhone } from '@/components/icons';
import { useRawJobbers } from '@/lib/hooks/data';
import { useAuth } from '@/components/providers/AuthProvider';
import { isAdmin } from '@/lib/types';
import { addRawJobber, removeRawJobber } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import type { RawJobber } from '@/lib/shopTypes';

export default function JobbersPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const admin = isAdmin(profile);
  const { data, loading, error, reload } = useRawJobbers();
  const [name, setName] = useState('');
  const [gst, setGst] = useState('');
  const [mobile, setMobile] = useState('');
  const [busy, setBusy] = useState(false);
  const [deleting, setDeleting] = useState<RawJobber | null>(null);

  const add = async () => {
    const n = name.trim();
    if (!n) return toast.show(t('Enter a name'), { error: true });
    setBusy(true);
    try {
      await addRawJobber(n, gst, mobile);
      setName('');
      setGst('');
      setMobile('');
      toast.show(t('Cutting master added'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const doDelete = async () => {
    if (!deleting) return;
    setBusy(true);
    try {
      await removeRawJobber(deleting.id);
      toast.show(t('Deleted'));
      setDeleting(null);
    } catch (e: any) {
      if (e?.code === '23503') toast.show(t('In use — cannot delete.'), { error: true });
      else toast.show(e?.message ?? `${e}`, { error: true });
      setDeleting(null);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="mx-auto max-w-3xl pb-10">
      <PageHeader title={t('Cutting masters')} subtitle={t('The jobbers who cut your cloth outside.')} />

      <Card className="mb-6">
        <form
          className="grid gap-3 sm:grid-cols-[1.4fr_1fr_1fr_auto] sm:items-end"
          onSubmit={(e) => {
            e.preventDefault();
            add();
          }}
        >
          <Input label={t('Name')} value={name} onChange={(e) => setName(e.target.value)} />
          <Input label={t('GST no.')} value={gst} onChange={(e) => setGst(e.target.value)} />
          <Input label={t('Mobile')} inputMode="tel" value={mobile} onChange={(e) => setMobile(e.target.value)} />
          <Button type="submit" busy={busy} icon={<IconPlus size={18} />} className="sm:h-11">
            {t('Add')}
          </Button>
        </form>
      </Card>

      {loading && data.length === 0 ? (
        <LoadingView />
      ) : error ? (
        <ErrorView message={error} onRetry={reload} />
      ) : data.length === 0 ? (
        <Card>
          <EmptyState icon={<IconTeam size={48} />} title={t('No cutting masters yet')} subtitle={t('Add one above.')} />
        </Card>
      ) : (
        <div className="grid gap-3 md:grid-cols-2">
          {data.map((j) => (
            <Card key={j.id} className="flex items-start justify-between gap-3">
              <div className="min-w-0">
                <p className="font-bold text-ink">{j.name}</p>
                {j.gst && <p className="text-sm text-muted">{t('GST no.')}: {j.gst}</p>}
                {j.mobile && (
                  <p className="flex items-center gap-1.5 text-sm text-muted">
                    <IconPhone size={14} /> {j.mobile}
                  </p>
                )}
              </div>
              {admin && (
                <Button variant="ghost" size="sm" icon={<IconTrash size={16} />} className="text-danger" onClick={() => setDeleting(j)}>
                  {t('Delete')}
                </Button>
              )}
            </Card>
          ))}
        </div>
      )}

      <ConfirmDialog
        open={!!deleting}
        onClose={() => setDeleting(null)}
        onConfirm={doDelete}
        title={t('Delete this cutting master?')}
        message={deleting?.name}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}
