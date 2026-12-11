'use client';

import { useMemo } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { KpiTile } from '@/components/ui/StatTile';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { IconLots, IconShirt, IconTeam } from '@/components/icons';
import {
  useFabricTypes,
  useRawChallan,
  useRawChallanLines,
  useRawInward,
  useRawJobbers,
  useRawLots,
  useUsedByLot,
} from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import { numStr } from '@/lib/format';
import { fabricCatLabel, round2, type FabricCat } from '@/lib/shopTypes';

const m = (n: number) => `${numStr(round2(n))} m`;

export default function StockPage() {
  const t = useT();
  const lotsH = useRawLots();
  const inwH = useRawInward();
  const fabH = useFabricTypes();
  const chH = useRawChallan();
  const lineH = useRawChallanLines();
  const jobH = useRawJobbers();
  const used = useUsedByLot();

  const loading = lotsH.loading || inwH.loading || fabH.loading;
  const error = lotsH.error || inwH.error || fabH.error;

  const inwMap = useMemo(() => Object.fromEntries(inwH.data.map((i) => [i.id, i])), [inwH.data]);
  const fabMap = useMemo(() => Object.fromEntries(fabH.data.map((f) => [f.id, f])), [fabH.data]);
  const chMap = useMemo(() => Object.fromEntries(chH.data.map((c) => [c.id, c])), [chH.data]);
  const jobMap = useMemo(() => Object.fromEntries(jobH.data.map((j) => [j.id, j])), [jobH.data]);

  // Per-fabric: received, balance (= received − used), with cutting (= received − balance).
  const perFabric = useMemo(() => {
    const acc: Record<string, { name: string; cat: FabricCat; received: number; balance: number }> = {};
    for (const lot of lotsH.data) {
      const inw = inwMap[lot.inwardId];
      const fab = inw?.fabricTypeId ? fabMap[inw.fabricTypeId] : null;
      if (!fab) continue;
      const bal = lot.metres - (used[lot.id] ?? 0);
      const row = acc[fab.id] ?? (acc[fab.id] = { name: fab.name, cat: fab.cat, received: 0, balance: 0 });
      row.received += lot.metres;
      row.balance += bal;
    }
    return Object.values(acc).sort((a, b) => a.name.localeCompare(b.name));
  }, [lotsH.data, inwMap, fabMap, used]);

  const topTotal = perFabric.filter((f) => f.cat === 'top').reduce((a, f) => a + f.balance, 0);
  const botTotal = perFabric.filter((f) => f.cat === 'bottom').reduce((a, f) => a + f.balance, 0);

  // With each cutting master: sum metres_used across their challans.
  const perMaster = useMemo(() => {
    const acc: Record<string, number> = {};
    for (const line of lineH.data) {
      const ch = chMap[line.challanId];
      const jid = ch?.jobberId;
      if (!jid) continue;
      acc[jid] = (acc[jid] ?? 0) + line.metresUsed;
    }
    return Object.entries(acc)
      .map(([jid, metres]) => ({ name: jobMap[jid]?.name ?? t('Unknown'), metres }))
      .filter((r) => r.metres > 0)
      .sort((a, b) => b.metres - a.metres);
  }, [lineH.data, chMap, jobMap, t]);

  if (loading && lotsH.data.length === 0) return <LoadingView />;
  if (error) return <ErrorView message={error} onRetry={lotsH.reload} />;

  const byCat = (c: FabricCat) => perFabric.filter((f) => f.cat === c);

  return (
    <div className="pb-10">
      <PageHeader title={t('Stock')} subtitle={t('Cloth in hand, and what is out with cutting.')} />

      <div className="mb-6 grid gap-4 sm:grid-cols-2">
        <KpiTile label={t('Top in hand')} value={m(topTotal)} icon={<IconShirt size={18} />} tone="accent" />
        <KpiTile label={t('Bottom in hand')} value={m(botTotal)} icon={<IconLots size={18} />} tone="info" />
      </div>

      {perFabric.length === 0 ? (
        <Card>
          <EmptyState icon={<IconShirt size={48} />} title={t('No stock yet')} subtitle={t('Add a stock inward to get started.')} />
        </Card>
      ) : (
        (['top', 'bottom'] as FabricCat[]).map((c) => {
          const list = byCat(c);
          if (list.length === 0) return null;
          return (
            <div key={c} className="mb-6">
              <SectionTitle>{t(fabricCatLabel[c])}</SectionTitle>
              <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
                {list.map((f) => {
                  const withCutting = f.received - f.balance;
                  return (
                    <Card key={f.name}>
                      <h3 className="font-head text-lg font-bold text-ink">{f.name}</h3>
                      <div className="mt-3 space-y-1.5 text-sm">
                        <div className="flex justify-between">
                          <span className="text-muted">{t('Balance')}</span>
                          <span className="font-bold text-primary">{m(f.balance)}</span>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-muted">{t('Received')}</span>
                          <span className="font-semibold text-ink">{m(f.received)}</span>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-muted">{t('With cutting')}</span>
                          <span className="font-semibold text-ink">{m(withCutting)}</span>
                        </div>
                      </div>
                    </Card>
                  );
                })}
              </div>
            </div>
          );
        })
      )}

      <SectionTitle>{t('With each cutting master')}</SectionTitle>
      {perMaster.length === 0 ? (
        <p className="text-sm text-muted">{t('Nothing out with cutting right now.')}</p>
      ) : (
        <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
          {perMaster.map((r) => (
            <Card key={r.name} className="flex items-center justify-between gap-3">
              <span className="flex items-center gap-2 font-semibold text-ink">
                <IconTeam size={16} className="text-muted" /> {r.name}
              </span>
              <span className="num font-bold text-ink">{m(r.metres)}</span>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}
