'use client';

import { useMemo, useState } from 'react';
import Link from 'next/link';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { IconPlus, IconScissors, IconChevronRight } from '@/components/icons';
import { useRawChallan, useRawChallanLines, useRawJobbers } from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import { dateDMY } from '@/lib/format';
import { NewChallanDialog } from './NewChallanDialog';

export default function ChallanPage() {
  const t = useT();
  const chH = useRawChallan();
  const lineH = useRawChallanLines();
  const jobH = useRawJobbers();
  const [open, setOpen] = useState(false);

  const jobMap = useMemo(() => Object.fromEntries(jobH.data.map((j) => [j.id, j])), [jobH.data]);
  const pcsByChallan = useMemo(() => {
    const m: Record<string, number> = {};
    for (const l of lineH.data) m[l.challanId] = (m[l.challanId] ?? 0) + l.pieces;
    return m;
  }, [lineH.data]);
  const coloursByChallan = useMemo(() => {
    const m: Record<string, string[]> = {};
    for (const l of lineH.data) (m[l.challanId] ??= []).push(l.colour);
    return m;
  }, [lineH.data]);

  return (
    <div className="pb-10">
      <PageHeader
        title={t('Challans')}
        subtitle={t('Cutting challans sent out or kept in the factory.')}
        actions={
          <Button icon={<IconPlus size={18} />} onClick={() => setOpen(true)}>
            {t('New challan')}
          </Button>
        }
      />

      {chH.loading && chH.data.length === 0 ? (
        <LoadingView />
      ) : chH.error ? (
        <ErrorView message={chH.error} onRetry={chH.reload} />
      ) : chH.data.length === 0 ? (
        <Card>
          <EmptyState
            icon={<IconScissors size={48} />}
            title={t('No challans yet')}
            subtitle={t('Create a cutting challan from cloth in stock.')}
            action={
              <Button icon={<IconPlus size={18} />} onClick={() => setOpen(true)}>
                {t('New challan')}
              </Button>
            }
          />
        </Card>
      ) : (
        <div className="grid gap-3 lg:grid-cols-2">
          {chH.data.map((c) => {
            const jobber = c.jobberId ? jobMap[c.jobberId] : null;
            const pcs = pcsByChallan[c.id] ?? 0;
            const colours = [...new Set(coloursByChallan[c.id] ?? [])];
            const received = c.recvDate != null;
            return (
              <Link key={c.id} href={`/shop/challan/${c.id}`}>
                <Card interactive className="flex items-center gap-3">
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <p className="font-bold text-ink">
                        {t('Ch')}. {c.challanNo} · {t('D')}.{c.designNo}
                      </p>
                      <Badge tone={c.jobType === 'factory' ? 'info' : 'accent'}>
                        {c.jobType === 'factory' ? t('Factory') : t('Outside')}
                      </Badge>
                      {c.factoryLotNo != null && <Badge tone="neutral">FL-{c.factoryLotNo}</Badge>}
                      {received && <Badge tone="success">{t('Received')}</Badge>}
                    </div>
                    <p className="mt-0.5 text-sm text-muted">
                      {dateDMY(c.chDate)}
                      {jobber ? ` · ${jobber.name}` : ''}
                      {` · ${pcs} ${t('pcs')}`}
                    </p>
                    {colours.length > 0 && (
                      <p className="mt-0.5 truncate text-xs text-muted">{colours.join(', ')}</p>
                    )}
                  </div>
                  <IconChevronRight size={18} className="shrink-0 text-muted" />
                </Card>
              </Link>
            );
          })}
        </div>
      )}

      <NewChallanDialog open={open} onClose={() => setOpen(false)} onSaved={() => setOpen(false)} />
    </div>
  );
}
