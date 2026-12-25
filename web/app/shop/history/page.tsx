'use client';

import { useMemo } from 'react';
import Link from 'next/link';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { Badge } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView } from '@/components/ui/Spinner';
import { IconDownload, IconScissors, IconChevronRight } from '@/components/icons';
import {
  useRawChallan,
  useRawChallanLines,
  useRawInward,
  useRawLots,
} from '@/lib/hooks/data';
import { useAuth } from '@/components/providers/AuthProvider';
import { canDeleteShop } from '@/lib/types';
import { useT } from '@/lib/i18n/context';
import { DeletedChallans } from '../RecentlyDeleted';
import { dateDMY } from '@/lib/format';

export default function ShopHistoryPage() {
  const t = useT();
  const chH = useRawChallan();
  const lineH = useRawChallanLines();
  const { profile } = useAuth();
  const canDelete = canDeleteShop(profile);
  const inwH = useRawInward();
  const lotsH = useRawLots();

  const lotsById = useMemo(() => Object.fromEntries(lotsH.data.map((l) => [l.id, l])), [lotsH.data]);
  const inwById = useMemo(() => Object.fromEntries(inwH.data.map((i) => [i.id, i])), [inwH.data]);
  const linesByChallan = useMemo(() => {
    const m: Record<string, typeof lineH.data> = {};
    for (const l of lineH.data) (m[l.challanId] ??= []).push(l);
    return m;
  }, [lineH.data]);

  const partyOf = (challanId: string): string => {
    const lot = linesByChallan[challanId]?.[0]?.rawLotId;
    const inw = lot ? inwById[lotsById[lot]?.inwardId] : null;
    return inw?.party ?? '';
  };

  const factoryLots = useMemo(
    () =>
      chH.data
        // a Factory challan not yet sent to the factory has no lot to list
        .filter((c) => (c.jobType === 'factory' && (c.lotId || c.closed)) || c.recvDate != null)
        .sort((a, b) => (b.factoryLotNo ?? 0) - (a.factoryLotNo ?? 0)),
    [chH.data],
  );

  const feed = useMemo(() => {
    const items: { key: string; kind: 'inward' | 'challan'; date: Date | null; title: string; sub: string; href?: string }[] = [];
    for (const i of inwH.data)
      items.push({
        key: `i-${i.id}`,
        kind: 'inward',
        date: i.inwDate,
        title: `${t('Stock inward')} · ${i.party}`,
        sub: i.partyChallanNo ? `${t('Challan')}: ${i.partyChallanNo}` : '',
      });
    for (const c of chH.data)
      items.push({
        key: `c-${c.id}`,
        kind: 'challan',
        date: c.chDate,
        title: `${t('Challan')} ${c.challanNo} · ${t('D')}.${c.designNo}`,
        sub: c.jobType === 'factory' ? t('Factory') : t('Outside job'),
        href: `/shop/challan/${c.id}`,
      });
    return items
      .sort((a, b) => (b.date?.getTime() ?? 0) - (a.date?.getTime() ?? 0))
      .slice(0, 40);
  }, [inwH.data, chH.data, t]);

  const loading = chH.loading || lineH.loading || inwH.loading;
  if (loading && chH.data.length === 0 && inwH.data.length === 0) return <LoadingView />;

  return (
    <div className="pb-10">
      <PageHeader title={t('Factory lots')} subtitle={t('Lots that came back from cutting, and recent activity.')} />

      <SectionTitle>{t('Factory lots')}</SectionTitle>
      {factoryLots.length === 0 ? (
        <Card className="mb-6">
          <EmptyState icon={<IconScissors size={44} />} title={t('No factory lots yet')} subtitle={t('A lot appears here when a challan is a factory job or goods are received.')} />
        </Card>
      ) : (
        <div className="mb-6 grid gap-3 lg:grid-cols-2">
          {factoryLots.map((c) => {
            const lines = linesByChallan[c.id] ?? [];
            const pcs = lines.reduce((a, l) => a + l.pieces, 0);
            const colours = [...new Set(lines.map((l) => l.colour))];
            return (
              <Link key={c.id} href={`/shop/challan/${c.id}`}>
                <Card interactive className="flex items-center gap-3">
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      {c.factoryLotNo != null && <Badge tone="info">FL-{c.factoryLotNo}</Badge>}
                      <span className="font-bold text-ink">{t('D')}.{c.designNo}</span>
                      <span className="text-sm text-muted">{pcs} {t('pcs')}</span>
                    </div>
                    <p className="mt-0.5 text-sm text-muted">
                      {partyOf(c.id)} · {dateDMY(c.recvDate ?? c.chDate)}
                    </p>
                    {colours.length > 0 && <p className="mt-0.5 truncate text-xs text-muted">{colours.join(', ')}</p>}
                  </div>
                  <IconChevronRight size={18} className="shrink-0 text-muted" />
                </Card>
              </Link>
            );
          })}
        </div>
      )}

      <SectionTitle>{t('Recent activity')}</SectionTitle>
      {feed.length === 0 ? (
        <p className="text-sm text-muted">{t('Nothing yet.')}</p>
      ) : (
        <Card padding="p-0">
          <ul className="divide-y divide-line">
            {feed.map((it) => {
              const inner = (
                <div className="flex items-center gap-3 p-3.5">
                  <span className="inline-flex h-9 w-9 items-center justify-center rounded-md bg-primary-soft text-primary">
                    {it.kind === 'inward' ? <IconDownload size={17} /> : <IconScissors size={17} />}
                  </span>
                  <div className="min-w-0 flex-1">
                    <p className="truncate font-semibold text-ink">{it.title}</p>
                    {it.sub && <p className="truncate text-xs text-muted">{it.sub}</p>}
                  </div>
                  <span className="shrink-0 text-xs text-muted">{dateDMY(it.date)}</span>
                </div>
              );
              return (
                <li key={it.key}>
                  {it.href ? <Link href={it.href} className="block hover:bg-surface-2">{inner}</Link> : inner}
                </li>
              );
            })}
          </ul>
        </Card>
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
    </div>
  );
}
