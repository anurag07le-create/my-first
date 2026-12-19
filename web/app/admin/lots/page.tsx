'use client';

import { useMemo, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useLots, useWorkerMap } from '@/lib/hooks/data';
import { useRealtimeList } from '@/lib/hooks/useRealtime';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { lotLabel } from '@/lib/format';
import { BUCKETS } from '@/lib/db/storage';
import { readOnly, parseLotLine, type Lot, type LotLine } from '@/lib/types';
import { PageHeader } from '@/components/ui/PageHeader';
import { SearchBar } from '@/components/ui/SearchBar';
import { Button } from '@/components/ui/Button';
import { Card } from '@/components/ui/Card';
import { DataTable, type Column } from '@/components/ui/DataTable';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { SupaImage } from '@/components/SupaImage';
import { IconPlus, IconChevronRight } from '@/components/icons';
import { LotStatus } from './_components/LotStatus';

function matches(l: Lot, raw: string): boolean {
  const q = raw.trim().toLowerCase();
  if (!q) return true;
  return (
    lotLabel(l.lotNo).toLowerCase().includes(q) ||
    String(l.lotNo) === q ||
    l.challanNo.toLowerCase().includes(q) ||
    l.designNo.toLowerCase().includes(q) ||
    l.colours.some((c) => c.toLowerCase().includes(q))
  );
}

export default function LotsPage() {
  const t = useT();
  const router = useRouter();
  const { profile } = useAuth();
  const { data, loading, error, reload } = useLots();
  const workers = useWorkerMap();
  const lines = useRealtimeList<LotLine>({ table: 'lot_lines', parse: parseLotLine });
  const [q, setQ] = useState('');

  // Earliest started stage per lot (0 = nothing started yet → "Open").
  const stageByLot = useMemo(() => {
    const m: Record<string, number> = {};
    for (const l of lines.data) {
      if (l.stage >= 1) m[l.lotId] = m[l.lotId] === undefined ? l.stage : Math.min(m[l.lotId], l.stage);
    }
    return m;
  }, [lines.data]);

  const all = useMemo(() => data ?? [], [data]);
  const list = useMemo(() => all.filter((l) => matches(l, q)), [all, q]);

  const columns: Column<Lot>[] = [
    {
      key: 'lot',
      header: t('Lot'),
      render: (l) => (
        <div className="flex items-center gap-3">
          <SupaImage bucket={BUCKETS.lot} path={l.photoUrl} width={44} height={44} rounded="rounded-md" zoomable={false} />
          <span className="font-head font-bold">{`${t('Lot')} ${lotLabel(l.lotNo)}`}</span>
        </div>
      ),
    },
    { key: 'design', header: t('Design'), render: (l) => l.designNo },
    { key: 'challan', header: t('Challan'), render: (l) => l.challanNo },
    {
      key: 'colours',
      header: t('Colours'),
      render: (l) => <span className="text-muted">{l.colours.join(', ') || '—'}</span>,
    },
    {
      key: 'master',
      header: t('Cutting master'),
      render: (l) => <span className="text-muted">{(l.masterId && workers[l.masterId]?.fullName) || '—'}</span>,
    },
    { key: 'invoice', header: t('Invoice'), render: (l) => l.invoiceNo || '—' },
    { key: 'status', header: t('Status'), render: (l) => <LotStatus lot={l} stage={stageByLot[l.id] ?? 0} /> },
  ];

  const mobileCard = (l: Lot) => {
    const colours = l.colours.join(', ');
    const master = l.masterId ? workers[l.masterId]?.fullName : '';
    return (
      <Card interactive className="flex items-center gap-3">
        <SupaImage bucket={BUCKETS.lot} path={l.photoUrl} width={48} height={48} rounded="rounded-[10px]" zoomable={false} />
        <div className="min-w-0 flex-1">
          <div className="font-head text-base font-bold text-ink">{`${t('Lot')} ${lotLabel(l.lotNo)}`}</div>
          <div className="truncate text-[13px] text-muted">
            {`${t('Design')} ${l.designNo}${colours ? ` · ${colours}` : ''}`}
          </div>
          {master && <div className="truncate text-[13px] text-muted">{`${t('cut by')} ${master}`}</div>}
        </div>
        <LotStatus lot={l} stage={stageByLot[l.id] ?? 0} />
        <IconChevronRight size={18} className="shrink-0 text-muted" />
      </Card>
    );
  };

  const ro = readOnly(profile);
  const newLotBtn = ro ? null : (
    <Link href="/admin/lots/new">
      <Button icon={<IconPlus size={18} />}>{t('New lot')}</Button>
    </Link>
  );

  let body: React.ReactNode;
  if (loading && !data) body = <LoadingView />;
  else if (error) body = <ErrorView message={`${t('Could not load lots.')}\n${String(error)}`} onRetry={reload} />;
  else if (all.length === 0)
    body = <EmptyState title={t('No lots yet')} subtitle={t('Tap "New lot" to create the first one.')} action={newLotBtn} />;
  else if (list.length === 0) body = <EmptyState title={t('No matching lots')} />;
  else
    body = (
      <DataTable
        columns={columns}
        rows={list}
        keyFn={(l) => l.id}
        onRowClick={(l) => router.push(`/admin/lots/${l.id}`)}
        mobileCard={mobileCard}
      />
    );

  return (
    <div>
      <PageHeader
        title={t('Lots')}
        subtitle={all.length ? `${list.length} / ${all.length}` : undefined}
        actions={newLotBtn}
      />
      <SearchBar
        className="mb-4 max-w-xl"
        value={q}
        onChange={setQ}
        placeholder={t('Search lot, challan, design, colour')}
      />
      {body}
    </div>
  );
}
