'use client';

import { useState } from 'react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { useToast } from '@/components/ui/Toast';
import { useQuery } from '@/lib/hooks/useRealtime';
import { deletedChallans, deletedInwards, restoreChallan, restoreInward } from '@/lib/db/shop';
import { useT } from '@/lib/i18n/context';
import { dateDMY, numStr } from '@/lib/format';
import { round2 } from '@/lib/shopTypes';

interface Props {
  /** The page's live list — a change to it refetches the deleted rows. */
  liveData: unknown;
  onRestored: () => void;
}

export function DeletedInwards({ liveData, onRestored }: Props) {
  const t = useT();
  const q = useQuery(() => deletedInwards(), [liveData]);
  const rows = (q.data ?? []).map(({ inward, lots, deletedAt }) => ({
    id: inward.id,
    title: inward.party || t('Party'),
    sub: [
      dateDMY(inward.inwDate),
      lots.map((l) => l.colour).join(', '),
      `${numStr(round2(lots.reduce((a, l) => a + l.metres, 0)))} m`,
    ]
      .filter(Boolean)
      .join(' · '),
    deletedAt,
  }));
  return <DeletedList rows={rows} error={q.error} restore={restoreInward} onRestored={onRestored} />;
}

export function DeletedChallans({ liveData, onRestored }: Props) {
  const t = useT();
  const q = useQuery(() => deletedChallans(), [liveData]);
  const rows = (q.data ?? []).map(({ challan, lines, deletedAt }) => ({
    id: challan.id,
    title: `${t('Ch')}. ${challan.challanNo} · ${t('D')}.${challan.designNo}`,
    sub: [
      dateDMY(challan.chDate),
      `${lines.reduce((a, l) => a + l.pieces, 0)} ${t('pcs')}`,
      [...new Set(lines.map((l) => l.colour))].join(', '),
    ]
      .filter(Boolean)
      .join(' · '),
    deletedAt,
  }));
  return <DeletedList rows={rows} error={q.error} restore={restoreChallan} onRestored={onRestored} />;
}

/** Collapsed-by-default list of soft-deleted rows, each with a Restore button. */
function DeletedList({
  rows,
  error,
  restore,
  onRestored,
}: {
  rows: { id: string; title: string; sub: string; deletedAt: Date }[];
  error: string | null;
  restore: (id: string) => Promise<void>;
  onRestored: () => void;
}) {
  const t = useT();
  const toast = useToast();
  const [busyId, setBusyId] = useState<string | null>(null);

  const doRestore = async (id: string) => {
    setBusyId(id);
    try {
      await restore(id);
      toast.show(t('Restored'));
      onRestored();
    } catch (e: any) {
      toast.show(e?.message ?? `${e}`, { error: true });
    } finally {
      setBusyId(null);
    }
  };

  return (
    <details className="mt-6">
      <summary className="cursor-pointer text-sm font-semibold text-muted">
        {t('Recently deleted')}
        {rows.length > 0 ? ` (${rows.length})` : ''}
      </summary>
      {error ? (
        <p className="mt-2 text-sm text-danger">{error}</p>
      ) : rows.length === 0 ? (
        <p className="mt-2 text-sm text-muted">{t('Nothing deleted recently')}</p>
      ) : (
        <Card className="mt-2" padding="p-0">
          <ul className="divide-y divide-line">
            {rows.map((r) => (
              <li key={r.id} className="flex items-center gap-3 p-3.5">
                <div className="min-w-0 flex-1">
                  <p className="truncate font-semibold text-ink">{r.title}</p>
                  <p className="truncate text-xs text-muted">{r.sub}</p>
                </div>
                <span className="shrink-0 text-xs text-muted">{dateDMY(r.deletedAt)}</span>
                <Button variant="outline" size="sm" busy={busyId === r.id} disabled={busyId !== null} onClick={() => doRestore(r.id)}>
                  {t('Restore')}
                </Button>
              </li>
            ))}
          </ul>
        </Card>
      )}
    </details>
  );
}
