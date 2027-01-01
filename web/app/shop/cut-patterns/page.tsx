'use client';

import { useEffect, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconTrash } from '@/components/icons';
import { useAuth } from '@/components/providers/AuthProvider';
import { isAdmin } from '@/lib/types';
import { listCutPatterns, addCutPattern, deleteCutPattern } from '@/lib/db/shop';
import type { CutPattern } from '@/lib/shopTypes';
import { useT } from '@/lib/i18n/context';

export default function CutPatternsPage() {
  const t = useT();
  const toast = useToast();
  const { profile } = useAuth();
  const admin = isAdmin(profile);
  const [list, setList] = useState<CutPattern[] | null>(null);
  const [name, setName] = useState('');
  const [top, setTop] = useState('');
  const [bottom, setBottom] = useState('');
  const [busy, setBusy] = useState(false);

  const reload = () => listCutPatterns().then(setList).catch(() => setList([]));
  useEffect(() => { reload(); }, []);

  const add = async () => {
    if (!name.trim()) return toast.show(t('Enter a pattern name'), { error: true });
    setBusy(true);
    try {
      await addCutPattern(name.trim(), top.trim() ? Number(top) : null, bottom.trim() ? Number(bottom) : null);
      setName(''); setTop(''); setBottom('');
      toast.show(t('Cut pattern added'));
      reload();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusy(false);
    }
  };

  const del = async (p: CutPattern) => {
    if (typeof window !== 'undefined' && !window.confirm(`${t('Delete')} ${p.name}?`)) return;
    try { await deleteCutPattern(p.id); toast.show(t('Deleted')); reload(); }
    catch (e: any) { toast.show(e?.message ?? `${e}`, { error: true }); }
  };

  return (
    <div className="mx-auto max-w-3xl pb-10">
      <PageHeader title={t('Cut patterns')} subtitle={t('Cutting styles (Top + Bottom cut) applied to any fabric on a challan.')} />

      {admin && (
        <Card className="mb-6">
          <form className="flex flex-col gap-3 sm:flex-row sm:items-end" onSubmit={(e) => { e.preventDefault(); add(); }}>
            <div className="flex-1"><Input label={t('Pattern name')} value={name} onChange={(e) => setName(e.target.value)} /></div>
            <div className="w-28"><Input label={t('Top cut')} inputMode="decimal" placeholder="1.40" value={top} onChange={(e) => setTop(e.target.value.replace(/[^\d.]/g, ''))} /></div>
            <div className="w-28"><Input label={t('Bottom cut')} inputMode="decimal" placeholder="1.45" value={bottom} onChange={(e) => setBottom(e.target.value.replace(/[^\d.]/g, ''))} /></div>
            <Button type="submit" busy={busy} icon={<IconPlus size={18} />} className="sm:h-11">{t('Add')}</Button>
          </form>
        </Card>
      )}

      {list == null ? (
        <LoadingView />
      ) : list.length === 0 ? (
        <Card><p className="text-sm text-muted">{t('No cut patterns yet.')}</p></Card>
      ) : (
        <div className="space-y-2">
          {list.map((p) => (
            <Card key={p.id} className="flex items-center justify-between gap-2">
              <span className="font-semibold text-ink">{p.name}</span>
              <span className="flex items-center gap-3 text-sm text-muted">
                <span>{t('Top')}: {p.topCut ?? '-'} · {t('Bottom')}: {p.bottomCut ?? '-'} {t('m/pc')}</span>
                {admin && (
                  <button className="text-danger" onClick={() => del(p)} aria-label={t('Delete')}><IconTrash size={16} /></button>
                )}
              </span>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}
