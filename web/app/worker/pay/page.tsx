'use client';

import { useMemo } from 'react';
import { useAuth } from '@/components/providers/AuthProvider';
import { useT } from '@/lib/i18n/context';
import { useRealtimeList } from '@/lib/hooks/useRealtime';
import { parseLotLine } from '@/lib/types';
import type { LotLine } from '@/lib/types';
import { PageHeader } from '@/components/ui/PageHeader';
import { Card } from '@/components/ui/Card';
import { StatTile } from '@/components/ui/StatTile';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { IconCheck, IconWallet } from '@/components/icons';
import { paySpec } from '../_lib';

/**
 * Workers cannot read payments (RLS) and must never see money. This shows only a
 * read-only section-wide count of recent output (pieces + jobs) and a pay note.
 */
export default function WorkerPayPage() {
  const t = useT();
  const { profile } = useAuth();
  const spec = paySpec(profile?.role);
  const lines = useRealtimeList<LotLine>({
    table: 'lot_lines',
    parse: parseLotLine,
    enabled: spec != null,
  });

  const { pieces, jobs } = useMemo(() => {
    let pieces = 0;
    let jobs = 0;
    if (!spec) return { pieces, jobs };
    const cutoff = Date.now() - 7 * 24 * 60 * 60 * 1000;
    for (const x of lines.data) {
      const raw = x.ts?.[spec.key];
      const d = raw ? new Date(String(raw)).getTime() : NaN;
      if (!Number.isNaN(d) && d > cutoff) {
        pieces += spec.pieces(x);
        jobs++;
      }
    }
    return { pieces, jobs };
  }, [spec, lines.data]);

  if (spec && lines.loading) return <LoadingView />;
  if (spec && lines.error) return <ErrorView message={lines.error} onRetry={lines.reload} />;

  return (
    <div className="mx-auto w-full max-w-2xl">
      <PageHeader title={t('My pay')} />
      <div className="flex flex-col gap-4">
        {spec && (
          <StatTile
            icon={<IconCheck size={24} />}
            label={`${t("Your section's recent output: last 7 days")} (${jobs} ${t('jobs')})`}
            value={String(pieces)}
            color="#16A34A"
          />
        )}
        <Card className="flex items-center gap-3">
          <span className="text-primary">
            <IconWallet size={24} />
          </span>
          <p className="text-sm text-ink">{t('Your pay is calculated and managed by the admin.')}</p>
        </Card>
      </div>
    </div>
  );
}
