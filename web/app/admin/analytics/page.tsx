'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { sb } from '@/lib/supabase/client';
import { useT } from '@/lib/i18n/context';
import { money } from '@/lib/format';
import { Card, SectionTitle } from '@/components/ui/Card';
import { StatTile } from '@/components/ui/StatTile';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { PageHeader } from '@/components/ui/PageHeader';
import { IconAnalytics, IconCheck, IconPay, IconShirt } from '@/components/icons';
import { COLORS, LotsDonut, OutputChart, PaymentsChart, WaitingChart } from './charts';

type Row = Record<string, any>;
interface Data {
  lots: Row[];
  lines: Row[];
  workers: Row[];
  payments: Row[];
}

const dt = (v: unknown): Date | null => {
  if (v == null) return null;
  const d = new Date(String(v));
  return isNaN(d.getTime()) ? null : d;
};
const int = (v: unknown): number => {
  const n = typeof v === 'number' ? v : parseInt(String(v ?? ''), 10);
  return Number.isFinite(n) ? Math.trunc(n) : 0;
};
const dbl = (v: unknown): number => {
  const n = typeof v === 'number' ? v : parseFloat(String(v ?? ''));
  return Number.isFinite(n) ? n : 0;
};
const dayOf = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate());

/** Index 0..13 (13 = today) or -1 when outside the 14-day window. */
function bucket(t: Date | null, today: Date): number {
  if (!t) return -1;
  const diff = Math.trunc((today.getTime() - dayOf(t).getTime()) / 3600000 / 24);
  if (diff < 0 || diff > 13) return -1;
  return 13 - diff;
}

function tsAt(line: Row, key: string): Date | null {
  const ts = line.ts;
  if (ts && typeof ts === 'object') return dt((ts as Row)[key]);
  return null;
}

async function rows(q: PromiseLike<{ data: any; error: any }>): Promise<Row[]> {
  const { data, error } = await q;
  if (error) throw error;
  return (data ?? []) as Row[];
}

async function load(): Promise<Data> {
  const [lots, lines, workers, payments] = await Promise.all([
    rows(sb.from('lots').select('id,lot_no,closed_at,created_at')),
    rows(sb.from('lot_lines').select('lot_id,stage,qty,recv_stitch,recv_trim,recv_iron,jobber_id,trimmer_id,packer_id,ts')),
    rows(sb.from('workers').select('id,full_name')),
    rows(sb.from('payments').select('worker_id,amount,paid_at')),
  ]);
  return { lots, lines, workers, payments };
}

function compute(data: Data) {
  const now = new Date();
  const today = dayOf(now);
  const weekAgo = new Date(now.getTime() - 7 * 86400000);

  const names = new Map<string, string>();
  for (const w of data.workers) names.set(String(w.id), String(w.full_name ?? 'Worker'));

  const openLotIds = new Set<string>();
  let open = 0, closed = 0, lotsClosedWeek = 0;
  for (const l of data.lots) {
    const c = dt(l.closed_at);
    if (!c) {
      open++;
      openLotIds.add(String(l.id));
    } else {
      closed++;
      if (c > weekAgo) lotsClosedWeek++;
    }
  }

  const packedPerDay = new Array<number>(14).fill(0);
  const paidPerDay = new Array<number>(14).fill(0);
  const waiting = [0, 0, 0, 0]; // Stitch, QC, Trim, Pack
  const handled = new Map<string, number>();
  let packedWeek = 0, paidWeek = 0, shortage = 0, given = 0;

  for (const ln of data.lines) {
    const stage = int(ln.stage);
    const qty = int(ln.qty);
    const q2 = ln.recv_stitch == null ? qty : int(ln.recv_stitch);
    const q3 = ln.recv_trim == null ? q2 : int(ln.recv_trim);
    const q4 = ln.recv_iron == null ? q3 : int(ln.recv_iron);

    if (stage >= 5) {
      const t = tsAt(ln, '5');
      if (t) {
        if (t > weekAgo) packedWeek += q4;
        const b = bucket(t, today);
        if (b >= 0) packedPerDay[b] += q4;
      }
    }
    const add = (id: unknown, n: number) => {
      if (id == null) return;
      handled.set(String(id), (handled.get(String(id)) ?? 0) + n);
    };
    if (stage >= 2) {
      add(ln.jobber_id, q2);
      given += qty;
      if (qty > q2) shortage += qty - q2;
    }
    if (stage >= 4) {
      add(ln.trimmer_id, q3);
      given += q2;
      if (q2 > q3) shortage += q2 - q3;
    }
    if (stage >= 5) {
      add(ln.packer_id, q4);
      given += q3;
      if (q3 > q4) shortage += q3 - q4;
    }
    if (openLotIds.has(String(ln.lot_id)) && stage < 5) {
      if (stage <= 1) waiting[0] += qty;
      else if (stage === 2) waiting[1] += q2;
      else if (stage === 3) waiting[2] += q3;
      else waiting[3] += q4;
    }
  }

  for (const p of data.payments) {
    const t = dt(p.paid_at);
    if (!t) continue;
    const amt = dbl(p.amount);
    if (t > weekAgo) paidWeek += amt;
    const b = bucket(t, today);
    if (b >= 0) paidPerDay[b] += amt;
  }

  const top = [...handled.entries()]
    .filter(([, v]) => v > 0)
    .sort((a, b) => b[1] - a[1])
    .slice(0, 5);

  const dayLabels = Array.from({ length: 14 }, (_, i) => {
    const d = new Date(today);
    d.setDate(d.getDate() - (13 - i));
    return `${d.getDate()}/${d.getMonth() + 1}`;
  });

  return { names, open, closed, lotsClosedWeek, packedPerDay, paidPerDay, packedWeek, paidWeek, waiting, top, shortage, given, dayLabels };
}

function Empty({ text }: { text: string }) {
  return <div className="flex h-20 items-center justify-center text-sm text-muted">{text}</div>;
}

export default function AnalyticsPage() {
  const t = useT();
  const [data, setData] = useState<Data | null>(null);
  const [err, setErr] = useState<string | null>(null);

  const reload = useCallback(() => {
    setData(null);
    setErr(null);
    load().then(setData).catch((e) => setErr(String(e?.message ?? e)));
  }, []);
  useEffect(reload, [reload]);

  const c = useMemo(() => (data ? compute(data) : null), [data]);

  const header = <PageHeader title={t('Analytics')} />;
  if (err) return <>{header}<ErrorView message={`${t('Could not load analytics.')}\n${err}`} onRetry={reload} /></>;
  if (!data || !c) return <>{header}<LoadingView /></>;
  if (!data.lots.length && !data.lines.length && !data.payments.length) {
    return (
      <>
        {header}
        <EmptyState icon={<IconAnalytics size={32} />} title={t('No data yet')} subtitle={t('Analytics will appear once lots and work are recorded.')} />
      </>
    );
  }

  const pcs = t('pcs');
  const hasOutput = c.packedPerDay.some((v) => v > 0);
  const hasPay = c.paidPerDay.some((v) => v > 0);
  const hasWaiting = c.waiting.some((v) => v > 0);

  const stageNames = ['Stitching', 'QC', 'Trimming', 'Packing'];
  const stageShort = ['Stitch', 'QC', 'Trim', 'Pack'];
  const stageColors = [COLORS.primary, COLORS.info, COLORS.warning, COLORS.mint];

  const insights: string[] = [];
  if (hasWaiting) {
    let mi = 0;
    for (let i = 1; i < 4; i++) if (c.waiting[i] > c.waiting[mi]) mi = i;
    insights.push(`Bottleneck: ${stageNames[mi]} has the most work waiting (${c.waiting[mi]} pieces in open lots).`);
  }
  if (c.top.length) {
    insights.push(`Top performer: ${c.names.get(c.top[0][0]) ?? 'Worker'} has handled ${c.top[0][1]} pieces across all stages.`);
  }
  if (c.given > 0) {
    insights.push(`Overall shortage rate is ${((c.shortage / c.given) * 100).toFixed(1)}% (${c.shortage} of ${c.given} pieces handed over came up short).`);
  }
  if (c.packedWeek > 0 || c.paidWeek > 0) {
    insights.push(`This week: ${c.packedWeek} pieces packed and ${money(c.paidWeek)} paid out.`);
  }

  const outData = c.dayLabels.map((label, i) => ({ label, value: c.packedPerDay[i] }));
  const payData = c.dayLabels.map((label, i) => ({ label, value: c.paidPerDay[i] }));
  const waitData = c.waiting.map((value, i) => ({ label: t(stageShort[i]), value, color: stageColors[i] }));
  const topMax = c.top.length ? c.top[0][1] : 0;

  return (
    <>
      {header}
      <div className="pb-8">
        <SectionTitle>{t('This week')}</SectionTitle>
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
          <StatTile label={t('Pieces packed')} value={String(c.packedWeek)} color={COLORS.primary} icon={<IconShirt size={22} />} />
          <StatTile label={t('Paid')} value={money(c.paidWeek)} color={COLORS.mint} icon={<IconPay size={22} />} />
          <StatTile label={t('Lots closed')} value={String(c.lotsClosedWeek)} color={COLORS.warning} icon={<IconCheck size={22} />} />
        </div>

        <div className="grid gap-x-4 lg:grid-cols-2">
          <div>
            <SectionTitle>{t('Output - last 14 days')}</SectionTitle>
            <Card>{hasOutput ? <OutputChart data={outData} unit={pcs} /> : <Empty text={t('No pieces packed in the last 14 days')} />}</Card>
          </div>
          <div>
            <SectionTitle>{t('Payments - last 14 days')}</SectionTitle>
            <Card>{hasPay ? <PaymentsChart data={payData} /> : <Empty text={t('No payments in the last 14 days')} />}</Card>
          </div>
          <div>
            <SectionTitle>{t('Top workers')}</SectionTitle>
            <Card>
              {!c.top.length ? (
                <Empty text={t('No worker activity yet')} />
              ) : (
                <ul className="flex flex-col gap-4">
                  {c.top.map(([id, v], i) => (
                    <li key={id}>
                      <div className="flex items-center justify-between gap-3 text-sm">
                        <span className="min-w-0 truncate font-semibold text-ink">
                          {i + 1}. {c.names.get(id) ?? t('Worker')}
                        </span>
                        <span className="shrink-0 text-muted tabular">{v} {pcs}</span>
                      </div>
                      <div className="mt-1 h-2 overflow-hidden rounded-full bg-line/50">
                        <div className="h-full rounded-full" style={{ width: `${topMax ? (v / topMax) * 100 : 0}%`, background: COLORS.primary }} />
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </Card>
          </div>
          <div>
            <SectionTitle>{t('Lots')}</SectionTitle>
            <Card>
              {c.open + c.closed === 0 ? (
                <Empty text={t('No lots yet')} />
              ) : (
                <LotsDonut open={c.open} closed={c.closed} openLabel={t('Open')} closedLabel={t('Closed')} />
              )}
            </Card>
          </div>
          <div>
            <SectionTitle>{t('Work waiting by stage')}</SectionTitle>
            <Card>{hasWaiting ? <WaitingChart data={waitData} unit={pcs} /> : <Empty text={t('Nothing waiting in open lots')} />}</Card>
          </div>
          <div>
            <SectionTitle>{t('Analysis')}</SectionTitle>
            <Card>
              {!insights.length ? (
                <Empty text={t('Not enough data for insights yet')} />
              ) : (
                <ul className="flex flex-col gap-3">
                  {insights.map((s) => (
                    <li key={s} className="flex items-start gap-2.5 text-sm text-ink">
                      <span className="mt-1.5 h-[7px] w-[7px] shrink-0 rounded-full" style={{ background: COLORS.primary }} />
                      <span>{t(s)}</span>
                    </li>
                  ))}
                </ul>
              )}
            </Card>
          </div>
        </div>
      </div>
    </>
  );
}
