'use client';

import { useEffect, useMemo, useState } from 'react';
import { useT } from '@/lib/i18n/context';
import { useRealtimeList } from '@/lib/hooks/useRealtime';
import { useLots } from '@/lib/hooks/data';
import { parseLotGroup, parseLotLine, type Lot, type LotGroup, type LotLine } from '@/lib/types';
import { ensureMyWorker, myWorkerRates, myPaidByLot } from '@/lib/db/lots';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { StatTile } from '@/components/ui/StatTile';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView } from '@/components/ui/Spinner';
import { IconWallet } from '@/components/icons';

const money = (n: number) => {
  const r = Math.round(n * 100) / 100;
  return r % 1 === 0 ? String(r) : r.toFixed(2);
};

interface Earn {
  role: string;
  pieces: number;
  amount: number;
  sizes: Record<string, number>;
}
interface LotCard {
  lotNo: number;
  designNo: string;
  total: number;
  paid: number;
  earns: Earn[];
}

/** A worker's own pay: the pieces, sizes and amount earned on each lot they
 *  worked on (rate from their own override, falling back to the lot rate). */
export default function WorkerPayPage() {
  const t = useT();
  const [myId, setMyId] = useState<string | null>(null);
  const [myRates, setMyRates] = useState<Record<string, number>>({});
  const [myPaid, setMyPaid] = useState<Record<string, number>>({});
  const [ready, setReady] = useState(false);

  useEffect(() => {
    let on = true;
    (async () => {
      try {
        const [id, rates, paid] = await Promise.all([ensureMyWorker(), myWorkerRates(), myPaidByLot()]);
        if (on) {
          setMyId(id);
          setMyRates(rates);
          setMyPaid(paid);
        }
      } catch {
        /* ignore */
      } finally {
        if (on) setReady(true);
      }
    })();
    return () => {
      on = false;
    };
  }, []);

  const lots = useLots();
  const linesH = useRealtimeList<LotLine>({ table: 'lot_lines', parse: parseLotLine });
  const groupsH = useRealtimeList<LotGroup>({ table: 'lot_groups', parse: parseLotGroup });

  const { grand, grandPaid, cards } = useMemo(() => {
    const out: LotCard[] = [];
    let grand = 0;
    let grandPaid = 0;
    if (!myId) return { grand, grandPaid, cards: out };
    const cutoff = Date.now() - 45 * 24 * 60 * 60 * 1000;
    const linesByLot: Record<string, LotLine[]> = {};
    for (const x of linesH.data) (linesByLot[x.lotId] ??= []).push(x);
    const groupType: Record<string, string> = {};
    for (const g of groupsH.data) groupType[g.id] = g.type;

    for (const lot of lots.data as Lot[]) {
      // Last 45 days on this screen; older earnings live in the admin reports.
      if (lot.createdAt && lot.createdAt.getTime() < cutoff) continue;
      const ll = linesByLot[lot.id] ?? [];
      if (!ll.length) continue;
      const gt = (x: LotLine) => groupType[x.groupId] ?? 'top';
      const rate = (dept: string, g: string) => myRates[`${dept}_${g}`] ?? lot.rates[`${dept}_${g}`] ?? 0;
      const mk = (role: string): Earn => ({ role, pieces: 0, amount: 0, sizes: {} });
      const accrue = (e: Earn, x: LotLine, pcs: number, dept: string) => {
        if (pcs <= 0) return;
        e.pieces += pcs;
        e.sizes[x.size] = (e.sizes[x.size] ?? 0) + pcs;
        e.amount += pcs * rate(dept, gt(x));
      };

      const earns: Earn[] = [];
      if (lot.masterId === myId) {
        const e = mk(t('Cutting'));
        for (const x of ll) accrue(e, x, x.qty, 'cut');
        if (e.pieces > 0) earns.push(e);
      }
      const stitch = mk(t('Stitching'));
      const trim = mk(t('Trimming'));
      const pack = mk(t('Packing'));
      for (const x of ll) {
        if (x.jobberId === myId && x.stage >= 2) accrue(stitch, x, x.q2, 'stitch');
        if (x.trimmerId === myId && x.stage >= 4) accrue(trim, x, x.q3, 'trim');
        if (x.packerId === myId && x.stage >= 5) accrue(pack, x, x.q4, 'iron');
      }
      for (const e of [stitch, trim, pack]) if (e.pieces > 0) earns.push(e);
      if (!earns.length) continue;
      const total = earns.reduce((a, e) => a + e.amount, 0);
      const paid = myPaid[lot.id] ?? 0;
      grand += total;
      grandPaid += paid > total ? total : paid;
      out.push({ lotNo: lot.lotNo, designNo: lot.designNo, total, paid, earns });
    }
    out.sort((a, b) => b.lotNo - a.lotNo);
    return { grand, grandPaid, cards: out };
  }, [myId, myRates, myPaid, lots.data, linesH.data, groupsH.data, t]);

  if (!ready || lots.loading || linesH.loading || groupsH.loading) return <LoadingView />;

  return (
    <div className="mx-auto w-full max-w-2xl">
      <PageHeader title={t('My pay')} />
      {cards.length === 0 ? (
        <Card>
          <EmptyState
            icon={<IconWallet size={48} />}
            title={t('No pay yet')}
            subtitle={t('Your earnings show here once your completed work is approved.')}
          />
        </Card>
      ) : (
        <div className="flex flex-col gap-4">
          <StatTile icon={<IconWallet size={24} />} label={t('Earned (last 45 days)')} value={`₹${money(grand)}`} color="rgb(var(--success))" />
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-lg bg-success/10 p-3">
              <p className="text-xs font-semibold text-success">{t('Paid')}</p>
              <p className="text-lg font-extrabold text-success">₹{money(grandPaid)}</p>
            </div>
            <div className="rounded-lg bg-danger/10 p-3">
              <p className="text-xs font-semibold text-danger">{t('Unpaid')}</p>
              <p className="text-lg font-extrabold text-danger">₹{money(grand - grandPaid)}</p>
            </div>
          </div>
          {cards.map((c) => {
            const fullyPaid = c.total > 0 && c.paid >= c.total;
            const partPaid = c.paid > 0 && c.paid < c.total;
            const cls = fullyPaid ? 'text-success' : partPaid ? 'text-warning' : 'text-danger';
            const status = fullyPaid ? t('Paid') : partPaid ? t('Part paid') : t('Unpaid');
            return (
            <Card key={c.lotNo}>
              <div className="flex items-center justify-between gap-2">
                <p className="font-bold text-ink">
                  {t('Lot')} {c.lotNo}
                  {c.designNo ? ` · ${c.designNo}` : ''}
                </p>
                <div className="flex items-center gap-2">
                  <span className={`rounded-pill px-2 py-0.5 text-xs font-bold ${cls}`}>{status}</span>
                  <p className={`font-bold ${cls}`}>₹{money(c.total)}</p>
                </div>
              </div>
              <div className="mt-2 space-y-1.5">
                {c.earns.map((e) => (
                  <div key={e.role}>
                    <div className="flex items-center justify-between">
                      <span className="text-sm font-semibold text-ink">
                        {e.role} · {e.pieces} {t('pcs')}
                      </span>
                      <span className="text-sm font-bold text-ink">₹{money(e.amount)}</span>
                    </div>
                    <p className="text-xs text-muted">
                      {Object.entries(e.sizes)
                        .map(([s, n]) => `${s} ${n}`)
                        .join(' · ')}
                    </p>
                  </div>
                ))}
              </div>
            </Card>
            );
          })}
          <p className="text-xs text-muted">{t('Green is paid, red is unpaid. Showing the last 45 days — older earnings are in the admin reports.')}</p>
        </div>
      )}
    </div>
  );
}
