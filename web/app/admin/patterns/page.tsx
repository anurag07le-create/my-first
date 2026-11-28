'use client';

import { useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { ConfirmDialog } from '@/components/ui/Dialog';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useToast } from '@/components/ui/Toast';
import { IconPlus, IconSettings, IconTrash } from '@/components/icons';
import { usePatterns } from '@/lib/hooks/data';
import { removePattern } from '@/lib/db/patterns';
import { useT } from '@/lib/i18n/context';
import { money } from '@/lib/format';
import type { RatePattern } from '@/lib/types';
import { DEPTS, GARMENTS, PatternDialog } from './PatternDialog';

/** Mirrors patterns_screen.dart. */
export default function PatternsPage() {
  const t = useT();
  const toast = useToast();
  const { data, loading, error, reload } = usePatterns();
  const [editing, setEditing] = useState<RatePattern | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [deleting, setDeleting] = useState<RatePattern | null>(null);
  const [busy, setBusy] = useState(false);

  const openNew = () => {
    setEditing(null);
    setFormOpen(true);
  };
  const openEdit = (p: RatePattern) => {
    setEditing(p);
    setFormOpen(true);
  };

  async function doDelete() {
    if (!deleting) return;
    setBusy(true);
    try {
      await removePattern(deleting.id);
      toast.show(t('Pattern deleted'));
      setDeleting(null);
    } catch (e: any) {
      if (e?.code === '23503') toast.show(t('In use on a lot — cannot delete.'), { error: true });
      else toast.show(`${t('Could not delete')}: ${e?.message ?? e}`, { error: true });
      setDeleting(null);
    } finally {
      setBusy(false);
    }
  }

  const list = data ?? [];

  return (
    <div>
      <PageHeader
        title={t('Rate patterns')}
        actions={
          <Button icon={<IconPlus size={18} />} onClick={openNew}>
            {t('Create a pattern')}
          </Button>
        }
      />

      {loading && list.length === 0 ? (
        <LoadingView />
      ) : error ? (
        <ErrorView message={`${t('Could not load patterns.')}\n${error}`} onRetry={reload} />
      ) : list.length === 0 ? (
        <Card>
          <EmptyState
            icon={<IconSettings size={48} />}
            title={t('No patterns yet')}
            subtitle={t('A pattern is a saved set of rates. Create one to reuse it on every lot.')}
            action={
              <Button icon={<IconPlus size={18} />} onClick={openNew}>
                {t('Create a pattern')}
              </Button>
            }
          />
        </Card>
      ) : (
        <>
          <p className="mb-4 max-w-2xl text-muted">
            {t(
              'A pattern is a saved set of rates. Pick one when you create a lot. Changing a pattern later does not change existing lots.',
            )}
          </p>
          <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
            {list.map((p) => (
              <Card key={p.id} className="flex flex-col">
                <h3 className="font-head text-lg font-bold text-ink">{p.name}</h3>
                <div className="mt-1 text-xs font-semibold uppercase tracking-wide text-muted">
                  {t('Rate per piece (₹)')}
                </div>
                <div className="mt-3 space-y-3">
                  {GARMENTS.map(([g, gLabel]) => {
                    const set = DEPTS.filter(([d]) => (p.rates[`${d}_${g}`] ?? 0) > 0);
                    return (
                      <div key={g}>
                        <div className="mb-1.5 text-sm font-bold text-ink">{t(gLabel)}</div>
                        {set.length === 0 ? (
                          <span className="text-sm text-muted">{t('not set')}</span>
                        ) : (
                          <div className="flex flex-wrap gap-1.5">
                            {set.map(([d, dLabel]) => (
                              <span
                                key={d}
                                className="rounded-full bg-primary/10 px-2.5 py-1 text-sm text-ink"
                              >
                                {t(dLabel)}{' '}
                                <span className="font-bold text-primary">{money(p.rates[`${d}_${g}`])}</span>
                              </span>
                            ))}
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
                <div className="mt-4 flex justify-end gap-1 border-t border-line pt-3">
                  <Button variant="ghost" size="sm" onClick={() => openEdit(p)}>
                    {t('Edit')}
                  </Button>
                  <Button variant="ghost" size="sm" icon={<IconTrash size={16} />} className="text-danger" onClick={() => setDeleting(p)}>
                    {t('Delete')}
                  </Button>
                </div>
              </Card>
            ))}
          </div>
        </>
      )}

      <PatternDialog open={formOpen} onClose={() => setFormOpen(false)} pattern={editing} all={list} />

      <ConfirmDialog
        open={!!deleting}
        onClose={() => setDeleting(null)}
        onConfirm={doDelete}
        title={t('Delete this pattern?')}
        message={`"${deleting?.name ?? ''}" ${t('will be removed. Lots already created keep their rates.')}`}
        confirmLabel={t('Delete')}
        danger
        busy={busy}
      />
    </div>
  );
}
