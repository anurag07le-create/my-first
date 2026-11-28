'use client';

import { useMemo } from 'react';
import { EmptyState } from '@/components/ui/EmptyState';
import { ErrorView, LoadingView } from '@/components/ui/Spinner';
import { PageHeader } from '@/components/ui/PageHeader';
import { IconCheck } from '@/components/icons';
import { useLots, usePendingLines, useWorkerMap } from '@/lib/hooks/data';
import { useT } from '@/lib/i18n/context';
import { ApprovalCard } from './_ApprovalCard';

export default function ApprovalsPage() {
  const t = useT();
  const pending = usePendingLines();
  const lots = useLots();
  const workers = useWorkerMap();

  const lotById = useMemo(() => new Map((lots.data ?? []).map((l) => [l.id, l])), [lots.data]);

  const lines = useMemo(
    () =>
      [...(pending.data ?? [])].sort(
        (a, b) => (a.pendingAt?.getTime() ?? 0) - (b.pendingAt?.getTime() ?? 0),
      ),
    [pending.data],
  );

  return (
    <div className="space-y-5">
      <PageHeader
        title={t('Pending approvals')}
        subtitle={lines.length ? `${lines.length} ${t('Approvals')}` : undefined}
      />
      {pending.loading ? (
        <LoadingView />
      ) : pending.error ? (
        <ErrorView message={String(pending.error)} onRetry={pending.reload} />
      ) : lines.length === 0 ? (
        <EmptyState icon={<IconCheck size={36} />} title={t('No submissions waiting')} />
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
          {lines.map((line) => (
            <ApprovalCard key={line.id} line={line} lot={lotById.get(line.lotId)} workers={workers} />
          ))}
        </div>
      )}
    </div>
  );
}
