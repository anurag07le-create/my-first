'use client';

import { useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Segmented } from '@/components/ui/Segmented';
import { ConfirmDialog } from '@/components/ui/Dialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconShirt, IconTrash } from '@/components/icons';
import { useFabricTypes } from '@/lib/hooks/data';
import { useAuth } from '@/components/providers/AuthProvider';
import { isAdmin } from '@/lib/types';
import { addFabricType, removeFabricType, setFabricAvgCut } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { FABRIC_CATS, fabricCatLabel, type FabricCat, type FabricType } from '@/lib/shopTypes';

export default function FabricsPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const admin = isAdmin(profile);
  const { data, loading, error, reload } = useFabricTypes();
  const [name, setName] = useState('');
  const [cat, setCat] = useState<FabricCat>('top');
  const [cut, setCut] = useState('');
  const [busy, setBusy] = useState(false);
  const [deleting, setDeleting] = useState<FabricType | null>(null);

  const add = async () => {
    const n = name.trim();
    if (!n) return toast.show(t('Enter a fabric name'), { error: true });
    setBusy(true);
    try {
      await addFabricType(n, cat, cut.trim() ? Number(cut) : null);
      setName('');
      setCut('');
      toast.show(t('Fabric added'));
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const editCut = async (f: FabricType) => {
    if (typeof window === 'undefined') return;
    const v = window.prompt(`${t('Average cut, m/pc')} — ${f.name}`, f.avgCut == null ? '' : String(f.avgCut));
    if (v === null) return;
    const n = v.trim() ? Number(v) : null;
    if (n != null && Number.isNaN(n)) return toast.show(t('Enter a valid number'), { error: true });
    try {
      await setFabricAvgCut(f.id, n);
      toast.show(t('Saved'));
      reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    }
  };

  const doDelete = async () => {
    if (!deleting) return;
    setBusy(true);
    try {
      await removeFabricType(deleting.id);
      toast.show(t('Fabric deleted'));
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
      <PageHeader title={t('Fabric types')} subtitle={t('The cloths you buy, grouped Top / Bottom.')} />

      <Card className="mb-6">
        <form
          className="flex flex-col gap-3 sm:flex-row sm:items-end"
          onSubmit={(e) => {
            e.preventDefault();
            add();
          }}
        >
          <div className="flex-1">
            <Input label={t('Fabric name')} placeholder={t('e.g. Cotton lycra')} value={name} onChange={(e) => setName(e.target.value)} />
          </div>
          <div>
            <span className="mb-1.5 block text-[13px] font-semibold text-ink-2">{t('Category')}</span>
            <Segmented
              value={cat}
              onChange={(v) => setCat(v as FabricCat)}
              options={FABRIC_CATS.map((c) => ({ value: c, label: t(fabricCatLabel[c]) }))}
            />
          </div>
          <div className="w-28">
            <Input
              label={t('Avg cut m/pc')}
              inputMode="decimal"
              placeholder="1.40"
              value={cut}
              onChange={(e) => setCut(e.target.value.replace(/[^\d.]/g, ''))}
            />
          </div>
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
          <EmptyState icon={<IconShirt size={48} />} title={t('No fabrics yet')} subtitle={t('Add a fabric above.')} />
        </Card>
      ) : (
        FABRIC_CATS.map((c) => {
          const list = data.filter((f) => f.cat === c);
          return (
            <div key={c} className="mb-6">
              <SectionTitle>{t(fabricCatLabel[c])}</SectionTitle>
              {list.length === 0 ? (
                <p className="text-sm text-muted">{t('None')}</p>
              ) : (
                <div className="flex flex-wrap gap-2">
                  {list.map((f) => (
                    <span key={f.id} className="inline-flex items-center gap-2 rounded-pill border border-line bg-surface-2 py-1.5 pl-3.5 pr-2 text-sm font-semibold text-ink">
                      {f.name}
                      {admin ? (
                        <button
                          onClick={() => editCut(f)}
                          title={t('Average cut, m/pc')}
                          className="rounded-full bg-primary-soft px-2 py-0.5 text-xs font-bold text-primary"
                        >
                          {f.avgCut != null ? `${f.avgCut}m` : t('set cut')}
                        </button>
                      ) : (
                        f.avgCut != null && <span className="text-xs text-muted">{f.avgCut}m</span>
                      )}
                      {admin && (
                        <button
                          onClick={() => setDeleting(f)}
                          aria-label={t('Delete')}
                          className="rounded-full p-1 text-muted transition hover:bg-danger/10 hover:text-danger"
                        >
                          <IconTrash size={14} />
                        </button>
                      )}
                    </span>
                  ))}
                </div>
              )}
            </div>
          );
        })
      )}

      <ConfirmDialog
        open={!!deleting}
        onClose={() => setDeleting(null)}
        onConfirm={doDelete}
        title={t('Delete this fabric?')}
        message={deleting?.name}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}
