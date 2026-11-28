'use client';

import { useMemo, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { StatusPill } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { IconCheck, IconPlus, IconWallet } from '@/components/icons';
import { useAdvanceBalances, useAdvances, useWorkers } from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import { dateShort, money } from '@/lib/format';
import type { Worker } from '@/lib/types';
import { GiveDialog, RepayDialog } from './Dialogs';

const WARN = '#B45309';

export default function AdvancesPage() {
  const t = useT();
  const workersQ = useWorkers();
  const advQ = useAdvances();
  const bal = useAdvanceBalances();
  const [give, setGive] = useState<{ preset: Worker | null } | null>(null);
  const [repay, setRepay] = useState<Worker | null>(null);

  const active = useMemo(
    () =>
      workersQ.data
        .filter((w) => w.isActive)
        .sort((a, b) => a.fullName.toLowerCase().localeCompare(b.fullName.toLowerCase())),
    [workersQ.data],
  );
  const withBal = active.filter((w) => (bal[w.id] ?? 0) > 0);
  const total = Object.values(bal).reduce((a, v) => a + (v > 0 ? v : 0), 0);
  const nameOf = useMemo(() => {
    const m: Record<string, string> = {};
    for (const w of workersQ.data) m[w.id] = w.fullName;
    return m;
  }, [workersQ.data]);

  const err = workersQ.error || advQ.error;
  const initialLoading = (workersQ.loading && !workersQ.data.length) || (advQ.loading && !advQ.data.length);
  if (err || initialLoading) {
    return (
      <div>
        <PageHeader title={t('Advances')} />
        {err ? <ErrorView message={String(err)} /> : <LoadingView />}
      </div>
    );
  }

  const recent = advQ.data.slice(0, 50);

  return (
    <div>
      <PageHeader
        title={t('Advances')}
        actions={
          <Button icon={<IconPlus size={18} />} onClick={() => setGive({ preset: null })}>
            {t('Give advance')}
          </Button>
        }
      />

      <div className="grid gap-5 lg:grid-cols-2">
        <div>
          <Card className="flex items-center gap-3">
            <span className="text-primary">
              <IconWallet size={26} />
            </span>
            <div className="flex-1 text-ink">{t('Total advances outstanding')}</div>
            <div className="font-head text-2xl font-extrabold tabular text-primary">{money(total)}</div>
          </Card>

          <SectionTitle>{t('Workers with an advance')}</SectionTitle>
          {withBal.length === 0 ? (
            <EmptyState icon={<IconCheck size={48} />} title={t('No outstanding advances')} className="py-10" />
          ) : (
            <div className="space-y-3">
              {withBal.map((w) => (
                <Card key={w.id}>
                  <div className="flex items-center justify-between gap-3">
                    <div className="truncate font-bold text-ink">{w.fullName}</div>
                    <div className="font-head text-lg font-extrabold tabular" style={{ color: WARN }}>
                      {money(bal[w.id] ?? 0)}
                    </div>
                  </div>
                  <div className="mt-3 grid grid-cols-2 gap-2">
                    <Button variant="outline" size="sm" onClick={() => setRepay(w)}>
                      {t('Record repayment')}
                    </Button>
                    <Button variant="outline" size="sm" onClick={() => setGive({ preset: w })}>
                      {t('Give more')}
                    </Button>
                  </div>
                </Card>
              ))}
            </div>
          )}
        </div>

        <div>
          <SectionTitle className="pt-0 lg:pt-1">{t('Recent entries')}</SectionTitle>
          {recent.length === 0 ? (
            <Card>
              <div className="py-6 text-center text-sm text-muted">{t('No outstanding advances')}</div>
            </Card>
          ) : (
            <Card padding="p-0">
              <ul className="divide-y divide-line">
                {recent.map((a) => {
                  const given = a.kind === 'given';
                  return (
                    <li key={a.id} className="flex items-center justify-between gap-3 px-4 py-3">
                      <div className="min-w-0">
                        <div className="truncate font-semibold text-ink">{nameOf[a.workerId] || t('Unknown')}</div>
                        <div className="text-xs text-muted">
                          {dateShort(a.createdAt)}
                          {a.note ? ` · ${a.note}` : ''}
                        </div>
                      </div>
                      <div className="flex shrink-0 flex-col items-end gap-1">
                        <div className="font-bold tabular text-ink">{money(a.amount)}</div>
                        <StatusPill fg={given ? '#B45309' : '#059669'} bg={given ? '#FEF3C7' : '#D1FAE5'}>
                          {given ? t('Given') : t('Repaid')}
                        </StatusPill>
                      </div>
                    </li>
                  );
                })}
              </ul>
            </Card>
          )}
        </div>
      </div>

      {give && <GiveDialog open onClose={() => setGive(null)} workers={active} preset={give.preset} />}
      {repay && <RepayDialog open onClose={() => setRepay(null)} worker={repay} balance={bal[repay.id] ?? 0} />}
    </div>
  );
}
