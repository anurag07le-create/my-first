'use client';

import Link from 'next/link';
import { useEffect, useMemo } from 'react';
import { useRouter } from 'next/navigation';
import { useT } from '@/lib/i18n/context';
import { useAuth } from '@/components/providers/AuthProvider';
import { money, lotLabel } from '@/lib/format';
import { lotIsClosed, payItemDue, parseLotLine, readOnly, type LotLine } from '@/lib/types';
import { useLots, useWorkers, usePatterns, useDues } from '@/lib/hooks/data';
import { useRealtimeList } from '@/lib/hooks/useRealtime';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card, SectionTitle } from '@/components/ui/Card';
import { StatTile } from '@/components/ui/StatTile';
import { StageChip } from '@/components/ui/Badge';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { IconLots, IconTeam, IconPatterns, IconPay, IconCheck } from '@/components/icons';

const BRAND = '#5B4BE4';
const WARNING = '#D97706';
const INFO = '#2563EB';
const SUCCESS = '#059669';

// bucket 0: stitching (stage 0-1), 1: QC (2), 2: trimming (3), 3: packing (4)
const NAMES = ['Stitching', 'QC', 'Trimming', 'Packing'];
const SHORT = ['Stitch', 'QC', 'Trim', 'Pack'];

export default function AdminDashboardPage() {
  const t = useT();
  const router = useRouter();
  const { profile } = useAuth();
  const ro = readOnly(profile);
  // Read-only viewers never see money — send them straight to the Lots list.
  useEffect(() => {
    if (ro) router.replace('/admin/lots');
  }, [ro, router]);
  const lots = useLots();
  const workers = useWorkers();
  const patterns = usePatterns();
  const dues = useDues();
  // All lot lines across lots (realtime); aggregated client-side.
  const lines = useRealtimeList<LotLine>({ table: 'lot_lines', parse: parseLotLine });

  const open = useMemo(
    () => lots.data.filter((l) => !lotIsClosed(l)).sort((a, b) => b.lotNo - a.lotNo),
    [lots.data],
  );
  const closedCount = lots.data.length - open.length;

  const linesByLot = useMemo(() => {
    const m = new Map<string, LotLine[]>();
    for (const l of lines.data) {
      const arr = m.get(l.lotId);
      if (arr) arr.push(l);
      else m.set(l.lotId, [l]);
    }
    return m;
  }, [lines.data]);

  const totals = useMemo(() => {
    const out = [0, 0, 0, 0];
    for (const lot of open) {
      for (const l of linesByLot.get(lot.id) ?? []) {
        if (l.stage < 0 || l.stage > 4) continue;
        const bucket = l.stage <= 1 ? 0 : l.stage - 1;
        out[bucket] += l.currentQty;
      }
    }
    return out;
  }, [open, linesByLot]);

  const outstanding = dues.data ? dues.data.reduce((a, b) => a + payItemDue(b), 0) : null;

  if (ro) return <LoadingView />;
  if (lots.loading) {
    return (
      <>
        <PageHeader title={t('Home')} />
        <LoadingView />
      </>
    );
  }
  if (lots.error) {
    return (
      <>
        <PageHeader title={t('Home')} />
        <ErrorView message={`${t('Could not load lots.')}\n${lots.error}`} onRetry={lots.reload} />
      </>
    );
  }

  const maxV = Math.max(...totals);
  const top = totals.indexOf(maxV);

  return (
    <>
      <PageHeader title={t('Home')} />

      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4 lg:gap-4">
        <Link href="/admin/lots" className="block">
          <StatTile
            label={t('Lots')}
            value={String(lots.data.length)}
            icon={<IconLots size={22} />}
            className="h-full"
          />
        </Link>
        <Link href="/admin/pay" className="block">
          <StatTile
            label={t('Outstanding')}
            value={outstanding == null ? '-' : money(outstanding)}
            color={WARNING}
            icon={<IconPay size={22} />}
            className="h-full"
          />
        </Link>
        <Link href="/admin/team" className="block">
          <StatTile
            label={t('People')}
            value={workers.loading ? '-' : String(workers.data.length)}
            color={INFO}
            icon={<IconTeam size={22} />}
            className="h-full"
          />
        </Link>
        <Link href="/admin/patterns" className="block">
          <StatTile
            label={t('Patterns')}
            value={patterns.loading ? '-' : String(patterns.data.length)}
            color={SUCCESS}
            icon={<IconPatterns size={22} />}
            className="h-full"
          />
        </Link>
      </div>

      <div className="grid gap-x-6 lg:grid-cols-2 lg:items-start">
        <section>
          <SectionTitle>{t('Work in progress')}</SectionTitle>
          <Card>
            {lines.loading ? (
              <LoadingView className="py-8" />
            ) : maxV === 0 ? (
              <div className="flex min-h-[48px] items-center gap-3">
                <span style={{ color: SUCCESS }}>
                  <IconCheck size={22} />
                </span>
                <p className="text-sm text-muted">
                  {t('All caught up - no pieces waiting at any stage.')}
                </p>
              </div>
            ) : (
              <div>
                <div className="flex h-44 items-end justify-around gap-3 border-b border-line/60 px-2">
                  {totals.map((v, i) => (
                    <div
                      key={i}
                      className="flex h-full flex-1 flex-col items-center justify-end gap-1"
                      title={`${t(NAMES[i])}: ${v} ${t('pcs')}`}
                    >
                      <span className="text-xs font-bold tabular text-ink">{v}</span>
                      <div
                        className="w-full max-w-[56px] rounded-t-md transition-all"
                        style={{
                          height: `${Math.max(2, (v / (maxV * 1.2)) * 100)}%`,
                          backgroundColor: i === top ? BRAND : `${BRAND}99`,
                        }}
                      />
                    </div>
                  ))}
                </div>
                <div className="flex justify-around gap-3 px-2 pt-2">
                  {SHORT.map((s) => (
                    <span key={s} className="flex-1 text-center text-xs text-muted">
                      {t(s)}
                    </span>
                  ))}
                </div>
                <div className="mt-4 flex min-h-[48px] items-center gap-3 rounded-md bg-[#FEF3C7]/60 px-3 py-2">
                  <svg width="22" height="22" viewBox="0 0 24 24" fill="none" style={{ color: WARNING }}>
                    <path
                      d="M12 3l10 18H2L12 3z M12 10v5 M12 18v.01"
                      stroke="currentColor"
                      strokeWidth="1.8"
                      strokeLinecap="round"
                      strokeLinejoin="round"
                    />
                  </svg>
                  <p className="text-sm font-bold text-ink">
                    {t('Bottleneck')}: {t(NAMES[top])} - {maxV} {t('pcs')}
                  </p>
                </div>
              </div>
            )}
          </Card>
        </section>

        <section>
          <SectionTitle>{t('Open lots')}</SectionTitle>
          <p className="pb-3 text-sm text-muted">
            {open.length} {t('open')} · {closedCount} {t('closed')}
          </p>
          {open.length === 0 ? (
            <Card>
              <EmptyState
                icon={<IconCheck size={48} />}
                title={t('No open lots')}
                className="py-10"
              />
            </Card>
          ) : (
            <div className="flex flex-col gap-2">
              {open.slice(0, 15).map((l) => (
                <LotProgressCard
                  key={l.id}
                  lotId={l.id}
                  lotNo={l.lotNo}
                  design={l.designNo}
                  lines={lines.loading ? null : (linesByLot.get(l.id) ?? [])}
                />
              ))}
            </div>
          )}
        </section>
      </div>
    </>
  );
}

function LotProgressCard({
  lotId,
  lotNo,
  design,
  lines,
}: {
  lotId: string;
  lotNo: number;
  design: string;
  lines: LotLine[] | null;
}) {
  const t = useT();
  const total = lines ? lines.reduce((a, b) => a + b.qty, 0) : 0;
  const done = lines ? lines.filter((l) => l.stage >= 5).reduce((a, b) => a + b.qty, 0) : 0;
  const waiting = lines ? lines.filter((l) => l.stage < 5) : [];
  const minStage = waiting.length === 0 ? 5 : Math.min(...waiting.map((l) => l.stage));

  return (
    <Link href={`/admin/lots/${lotId}`} className="block">
      <Card interactive className="min-h-[48px]">
        <div className="flex items-center gap-2">
          <div className="min-w-0 flex-1 truncate font-bold text-ink">
            {t('Lot')} {lotLabel(lotNo)}
            {design ? `  ·  ${design}` : ''}
          </div>
          {lines && waiting.length > 0 && <StageChip stage={minStage} />}
          {lines && waiting.length === 0 && (
            <span style={{ color: SUCCESS }}>
              <IconCheck size={20} />
            </span>
          )}
        </div>
        {lines && total > 0 && (
          <div className="mt-2">
            <div className="h-1.5 w-full overflow-hidden rounded-pill bg-line/60">
              <div
                className="h-full rounded-pill"
                style={{ width: `${(done / total) * 100}%`, backgroundColor: BRAND }}
              />
            </div>
            <p className="mt-1 text-xs text-muted">
              {done} {t('of')} {total} {t('pieces packed')}
            </p>
          </div>
        )}
      </Card>
    </Link>
  );
}
