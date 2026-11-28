'use client';

import { useMemo, useState } from 'react';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { StatTile } from '@/components/ui/StatTile';
import { StatusPill } from '@/components/ui/Badge';
import { Segmented } from '@/components/ui/Segmented';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { IconCheck, IconHistory, IconPay, IconWallet } from '@/components/icons';
import { useAdvanceBalances, useDues } from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import { lotLabel, money } from '@/lib/format';
import { payItemDue, type PayItem } from '@/lib/types';
import { PayDialog } from './PayDialog';
import { HistoryDialog } from './HistoryDialog';

type Filter = 'unpaid' | 'paid' | 'all';

const WARN = '#B45309';
const OK = '#059669';

export default function PayPage() {
  const t = useT();
  const { data, loading, error, reload } = useDues();
  const balances = useAdvanceBalances();
  const [filter, setFilter] = useState<Filter>('unpaid');
  const [paying, setPaying] = useState<{ name: string; unpaid: PayItem[] } | null>(null);
  const [historyOpen, setHistoryOpen] = useState(false);

  const items = useMemo(() => data ?? [], [data]);
  const outstanding = items.reduce((a, i) => a + payItemDue(i), 0);
  const paidTotal = items.reduce((a, i) => a + Math.min(i.paid, i.amount), 0);

  const groups = useMemo(() => {
    const shown = items.filter((i) =>
      filter === 'unpaid' ? payItemDue(i) > 0 : filter === 'paid' ? payItemDue(i) <= 0 : true,
    );
    const by: Record<string, PayItem[]> = {};
    for (const i of shown) (by[i.payeeName || 'Unknown'] ??= []).push(i);
    return Object.keys(by)
      .sort()
      .map((name) => ({ name, items: by[name] }));
  }, [items, filter]);

  return (
    <div>
      <PageHeader
        title={t('Pay')}
        actions={
          <Button variant="outline" size="sm" icon={<IconHistory size={18} />} onClick={() => setHistoryOpen(true)}>
            {t('Payment history')}
          </Button>
        }
      />

      {loading && !data ? (
        <LoadingView />
      ) : error && !data ? (
        <ErrorView message={error} onRetry={reload} />
      ) : (
        <div className="space-y-5">
          <div className="grid grid-cols-2 gap-3 lg:max-w-xl">
            <StatTile label={t('Outstanding')} value={money(outstanding)} color={WARN} icon={<IconWallet size={22} />} />
            <StatTile label={t('Paid')} value={money(paidTotal)} color={OK} icon={<IconCheck size={22} />} />
          </div>

          <Segmented
            value={filter}
            onChange={(v) => setFilter(v as Filter)}
            options={[
              { value: 'unpaid', label: t('Unpaid') },
              { value: 'paid', label: t('Paid') },
              { value: 'all', label: t('All') },
            ]}
          />

          {groups.length === 0 ? (
            <EmptyState
              icon={<IconPay size={48} />}
              title={t('Nothing here')}
              subtitle={t('No payments match this filter.')}
            />
          ) : (
            <div className="grid grid-cols-1 gap-4 xl:grid-cols-2">
              {groups.map((g) => (
                <PersonCard
                  key={g.name}
                  name={g.name}
                  items={g.items}
                  advance={g.items.length ? (balances[g.items[0].workerId] ?? 0) : 0}
                  onPay={(unpaid) => setPaying({ name: g.name, unpaid })}
                />
              ))}
            </div>
          )}
        </div>
      )}

      {paying && (
        <PayDialog
          open
          onClose={() => setPaying(null)}
          name={paying.name}
          unpaid={paying.unpaid}
          balance={balances[paying.unpaid[0]?.workerId] ?? 0}
          onDone={reload}
        />
      )}
      <HistoryDialog open={historyOpen} onClose={() => setHistoryOpen(false)} />
    </div>
  );
}

function PersonCard({
  name,
  items,
  advance,
  onPay,
}: {
  name: string;
  items: PayItem[];
  advance: number;
  onPay: (unpaid: PayItem[]) => void;
}) {
  const t = useT();
  const unpaid = items.filter((i) => payItemDue(i) > 0);
  const totalDue = unpaid.reduce((a, i) => a + payItemDue(i), 0);
  const lotCount = new Set(items.map((i) => i.lotId)).size;

  return (
    <Card padding="p-4 sm:p-5" className="flex flex-col">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <div className="truncate font-head text-lg font-bold text-ink">{name}</div>
          <div className="text-sm text-muted">
            {lotCount} {lotCount === 1 ? t('lot') : t('lots')}
          </div>
        </div>
        <div className="font-head text-xl font-extrabold tabular" style={{ color: totalDue > 0 ? WARN : OK }}>
          {money(totalDue)}
        </div>
      </div>
      {advance > 0 && (
        <div className="mt-1 text-xs font-semibold" style={{ color: WARN }}>
          {t('Advance outstanding')}: {money(advance)}
        </div>
      )}

      <div className="my-3 divide-y divide-line border-t border-line">
        {items.map((i) => (
          <ItemRow key={`${i.lotId}|${i.payKey}`} item={i} />
        ))}
      </div>

      {unpaid.length > 0 && (
        <Button className="mt-auto" fullWidth size="lg" icon={<IconCheck size={20} />} onClick={() => onPay(unpaid)}>
          Mark {money(totalDue)} paid
        </Button>
      )}
    </Card>
  );
}

function ItemRow({ item }: { item: PayItem }) {
  const t = useT();
  const due = payItemDue(item);
  const fullyPaid = due <= 0;
  const partly = !fullyPaid && item.paid > 0;
  const [label, fg, bg] = fullyPaid
    ? [t('Paid'), '#059669', '#D1FAE5']
    : partly
      ? [t('Due'), '#B45309', '#FEF3C7']
      : [t('Unpaid'), '#BE123C', '#FFE4E6'];
  const sub = [`${item.pieces} pcs`, item.calc].filter(Boolean).join(' · ');

  return (
    <div className="flex items-center justify-between gap-3 py-2.5">
      <div className="min-w-0">
        <div className="font-semibold text-ink">
          Lot {lotLabel(item.lotNo)} · {item.kind}
        </div>
        <div className="text-xs text-muted">{sub}</div>
      </div>
      <div className="flex shrink-0 flex-col items-end gap-1">
        <div className="font-bold tabular text-ink">{money(fullyPaid ? item.amount : due)}</div>
        <StatusPill fg={fg} bg={bg}>
          {label}
        </StatusPill>
      </div>
    </div>
  );
}
