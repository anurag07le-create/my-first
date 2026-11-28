'use client';

import { useMemo } from 'react';
import { Dialog } from '@/components/ui/Dialog';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { useQuery } from '@/lib/hooks/useRealtime';
import { useLots, useWorkerMap } from '@/lib/hooks/data';
import { paymentHistory } from '@/lib/db/payments';
import { useT } from '@/lib/i18n/context';
import { dateShort, lotLabel, money } from '@/lib/format';
import { payModeLabel } from '@/lib/types';
import { IconHistory } from '@/components/icons';

/** Mirrors _HistoryScreen in pay_screen.dart. */
export function HistoryDialog({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useT();
  const { data, loading, error, reload } = useQuery(() => paymentHistory(), [open], open);
  const workers = useWorkerMap();
  const { data: lots } = useLots();
  const lotNo = useMemo(() => {
    const m: Record<string, number> = {};
    for (const l of lots) m[l.id] = l.lotNo;
    return m;
  }, [lots]);

  return (
    <Dialog open={open} onClose={onClose} title={t('Payment history')} size="lg">
      {loading && !data ? (
        <LoadingView />
      ) : error ? (
        <ErrorView message={error} onRetry={reload} />
      ) : !data || data.length === 0 ? (
        <EmptyState
          icon={<IconHistory size={48} />}
          title={t('No payments yet')}
          subtitle={t('Recorded payments appear here.')}
        />
      ) : (
        <ul className="divide-y divide-line">
          {data.map((p) => {
            const who = (p.workerId && workers[p.workerId]?.fullName) || '';
            const no = p.lotId ? lotNo[p.lotId] : undefined;
            const sub = [no != null ? `Lot ${lotLabel(no)}` : '', p.kind, t(payModeLabel[p.mode])]
              .filter(Boolean)
              .join(' · ');
            return (
              <li key={p.id} className="flex items-start justify-between gap-3 py-3">
                <div className="min-w-0">
                  <div className="font-bold text-ink">{who || t('Unknown')}</div>
                  <div className="text-sm text-ink/80">{sub}</div>
                  <div className="text-xs text-muted">{dateShort(p.paidAt)}</div>
                  {p.note && <div className="mt-0.5 text-xs italic text-muted">{p.note}</div>}
                </div>
                <div className="font-head font-extrabold tabular text-ink">{money(p.amount)}</div>
              </li>
            );
          })}
        </ul>
      )}
    </Dialog>
  );
}
