'use client';

import { useMemo, useState } from 'react';
import Link from 'next/link';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { IconPlus, IconScissors, IconChevronRight } from '@/components/icons';
import { SupaImage } from '@/components/SupaImage';
import { BUCKETS } from '@/lib/db/storage';
import { useRawChallan, useRawChallanLines, useRawJobbers } from '@/lib/hooks/data';
import { useAuth } from '@/components/providers/AuthProvider';
import { canDeleteShop } from '@/lib/types';
import { useT } from '@/lib/i18n/context';
import { DeletedChallans } from '../RecentlyDeleted';
import { dateDMY } from '@/lib/format';
import { NewChallanDialog } from './NewChallanDialog';

export default function ChallanPage() {
  const t = useT();
  const chH = useRawChallan();
  const lineH = useRawChallanLines();
  const { profile } = useAuth();
  const canDelete = canDeleteShop(profile);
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

  const active = useMemo(() => chH.data.filter((c) => !c.closed), [chH.data]);
  const closed = useMemo(() => chH.data.filter((c) => c.closed), [chH.data]);

  const renderCard = (c: (typeof chH.data)[number]) => {
    const jobber = c.jobberId ? jobMap[c.jobberId] : null;
    const pcs = pcsByChallan[c.id] ?? 0;
    const colours = [...new Set(coloursByChallan[c.id] ?? [])];
    const received = c.recvDate != null;
    return (
      <Link key={c.id} href={`/shop/challan/${c.id}`}>
        <Card interactive className="flex items-center gap-3">
          {c.photoUrl && (
            <SupaImage bucket={BUCKETS.lot} path={c.photoUrl} width={48} height={48} className="shrink-0" zoomable={false} />
          )}
          <div className="min-w-0 flex-1">
            <div className="flex flex-wrap items-center gap-2">
              <p className="font-bold text-ink">
                {t('Ch')}. {c.challanNo} · {t('D')}.{c.designNo}
              </p>
              <Badge tone={c.jobType === 'factory' ? 'info' : c.jobType === 'outside' ? 'accent' : 'warning'}>
                {c.jobType === 'factory' ? t('Factory') : c.jobType === 'outside' ? t('Outside') : t('Add-on task')}
              </Badge>
              {c.factoryLotNo != null && <Badge tone="neutral">FL-{c.factoryLotNo}</Badge>}
              {c.jobType !== 'factory' && c.jobType !== 'outside' && !c.lotId && !c.closed ? (
                <Badge tone="warning">{t('Not assigned yet')}</Badge>
              ) : c.jobType === 'factory' && !c.lotId && !c.closed ? (
                <Badge tone="warning">{t('Not sent to factory yet')}</Badge>
              ) : c.jobType === 'factory' && c.lotId ? (
                c.closed ? (
                  <Badge tone="success">{t('Lot completed')}</Badge>
                ) : (
                  <Badge tone="info">{t('Open — lot in progress')}</Badge>
                )
              ) : (
                received &&
                (c.closed ? (
                  <Badge tone="success">{t('Received')}</Badge>
                ) : (
                  <Badge tone="neutral">{t('Partial — open')}</Badge>
                ))
              )}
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
  };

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
        <>
          {active.length > 0 && (
            <>
              <SectionTitle>{t('Active')} ({active.length})</SectionTitle>
              <div className="mb-6 grid gap-3 lg:grid-cols-2">
                {active.map(renderCard)}
              </div>
            </>
          )}
          {closed.length > 0 && (
            <>
              <SectionTitle>{t('Closed')} ({closed.length})</SectionTitle>
              <div className="grid gap-3 lg:grid-cols-2">
                {closed.map(renderCard)}
              </div>
            </>
          )}
        </>
      )}

      {canDelete && (
        <DeletedChallans
          liveData={chH.data}
          onRestored={() => {
            chH.reload();
            lineH.reload();
          }}
        />
      )}

      <NewChallanDialog open={open} onClose={() => setOpen(false)} onSaved={() => setOpen(false)} />
    </div>
  );
}
