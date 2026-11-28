'use client';

import { Card } from '@/components/ui/Card';
import { DataTable, type Column } from '@/components/ui/DataTable';
import { IconHistory, IconLots, IconWallet } from '@/components/icons';
import { dateOnly, dateShort } from '@/lib/format';
import { useT } from '@/lib/i18n/context';
import type { ActivityEvent } from '@/lib/types';

export type HistFilter = 'all' | 'payments' | 'lots' | 'money';

export interface HistRow {
  e: ActivityEvent;
  lot: string | null;
  actor: string | null;
  isPayment: boolean;
}

export function isPaymentText(event: string): boolean {
  const s = event.toLowerCase();
  return s.includes('paid') || s.includes('payment');
}

function kindOf(r: HistRow): 'pay' | 'lot' | 'other' {
  if (r.isPayment || r.e.isFin) return 'pay';
  return r.e.lotId ? 'lot' : 'other';
}

function EntryIcon({ row }: { row: HistRow }) {
  const k = kindOf(row);
  const cls =
    k === 'pay'
      ? 'bg-success-bg text-success'
      : k === 'lot'
        ? 'bg-primary/10 text-primary'
        : 'bg-field text-muted';
  return (
    <span className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-sm ${cls}`}>
      {k === 'pay' ? <IconWallet size={20} /> : k === 'lot' ? <IconLots size={20} /> : <IconHistory size={20} />}
    </span>
  );
}

export function HistoryList({ rows }: { rows: HistRow[] }) {
  const t = useT();
  const unknown = t('Unknown date');
  const text = (r: HistRow) => (r.e.event.trim() === '' ? t('Activity') : r.e.event);

  // Mobile: grouped by day, like the mobile timeline.
  const groups: { day: string; items: HistRow[] }[] = [];
  for (const r of rows) {
    const day = r.e.createdAt ? dateOnly(r.e.createdAt) : unknown;
    const last = groups[groups.length - 1];
    if (last && last.day === day) last.items.push(r);
    else groups.push({ day, items: [r] });
  }

  const columns: Column<HistRow>[] = [
    {
      key: 'event',
      header: t('Activity'),
      render: (r) => (
        <div className="flex items-center gap-3">
          <EntryIcon row={r} />
          <span className="font-semibold text-ink">{text(r)}</span>
        </div>
      ),
    },
    { key: 'lot', header: t('Lots'), render: (r) => <span className="text-muted">{r.lot ?? '—'}</span> },
    { key: 'actor', header: t('By'), render: (r) => <span className="text-muted">{r.actor ?? '—'}</span> },
    {
      key: 'when',
      header: t('Date'),
      align: 'right',
      className: 'whitespace-nowrap',
      render: (r) => <span className="text-muted">{r.e.createdAt ? dateShort(r.e.createdAt) : unknown}</span>,
    },
  ];

  return (
    <>
      <div className="hidden lg:block">
        <DataTable columns={columns} rows={rows} keyFn={(r) => String(r.e.id)} />
      </div>

      <div className="lg:hidden">
        {groups.map((g) => (
          <section key={g.day}>
            <h2 className="pb-2 pt-4 font-head text-sm font-bold text-muted">{g.day}</h2>
            <div className="flex flex-col gap-2">
              {g.items.map((r) => {
                const meta = [r.lot, r.actor, r.e.createdAt ? dateShort(r.e.createdAt) : null]
                  .filter(Boolean)
                  .join(' · ');
                return (
                  <Card key={r.e.id} padding="p-3">
                    <div className="flex items-start gap-3">
                      <EntryIcon row={r} />
                      <div className="min-w-0 flex-1">
                        <p className="break-words text-[15px] font-semibold text-ink">{text(r)}</p>
                        {meta && <p className="mt-0.5 text-xs text-muted">{meta}</p>}
                      </div>
                    </div>
                  </Card>
                );
              })}
            </div>
          </section>
        ))}
      </div>
    </>
  );
}
