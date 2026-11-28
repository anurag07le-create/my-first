'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { sb } from '@/lib/supabase/client';
import { parseActivity, type ActivityEvent } from '@/lib/types';
import { useLots } from '@/lib/hooks/data';
import { lotLabel } from '@/lib/format';
import { useT } from '@/lib/i18n/context';
import { PageHeader } from '@/components/ui/PageHeader';
import { Segmented } from '@/components/ui/Segmented';
import { EmptyState } from '@/components/ui/EmptyState';
import { LoadingView, ErrorView } from '@/components/ui/Spinner';
import { IconHistory } from '@/components/icons';
import { HistoryList, isPaymentText, type HistFilter, type HistRow } from './_components/HistoryList';

export default function Page() {
  const t = useT();
  const lots = useLots();
  const [events, setEvents] = useState<ActivityEvent[] | null>(null);
  const [names, setNames] = useState<Record<string, string>>({});
  const [error, setError] = useState<string | null>(null);
  const [filter, setFilter] = useState<HistFilter>('all');

  const load = useCallback(async () => {
    setError(null);
    try {
      const [log, profs] = await Promise.all([
        sb.from('activity_log').select('*').order('created_at', { ascending: false }).limit(500),
        sb.from('profiles').select('id,full_name'),
      ]);
      if (log.error) throw log.error;
      setEvents((log.data ?? []).map((m) => parseActivity(m)));
      const n: Record<string, string> = {};
      for (const p of (profs.data ?? []) as { id: string; full_name: string | null }[]) {
        const nm = (p.full_name ?? '').trim();
        if (nm) n[p.id] = nm;
      }
      setNames(n);
    } catch (e: any) {
      setError(String(e?.message ?? e));
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const rows: HistRow[] = useMemo(() => {
    const lotMap = new Map<string, string>();
    for (const l of lots.data ?? []) lotMap.set(l.id, `${t('Lot')} ${lotLabel(l.lotNo)}`);
    return (events ?? [])
      .map((e) => ({
        e,
        lot: e.lotId ? (lotMap.get(e.lotId) ?? null) : null,
        actor: e.actorId ? (names[e.actorId] ?? null) : null,
        isPayment: isPaymentText(e.event),
      }))
      .filter((r) => {
        switch (filter) {
          case 'payments':
            return r.isPayment;
          case 'lots':
            return r.e.lotId != null;
          case 'money':
            return r.e.isFin;
          default:
            return true;
        }
      });
  }, [events, names, lots.data, filter, t]);

  let body: React.ReactNode;
  if (error) body = <ErrorView message={`${t('Could not load history.')}\n${error}`} onRetry={load} />;
  else if (events === null) body = <LoadingView />;
  else if (rows.length === 0)
    body = (
      <EmptyState
        icon={<IconHistory size={48} />}
        title={t('No history yet')}
        subtitle={t('Activity will show up here.')}
      />
    );
  else body = <HistoryList rows={rows} />;

  return (
    <div>
      <PageHeader title={t('History')} />
      <div className="mb-2 overflow-x-auto scroll-thin">
        <Segmented
          value={filter}
          onChange={(v) => setFilter(v as HistFilter)}
          options={[
            { value: 'all', label: t('All') },
            { value: 'payments', label: t('Payments') },
            { value: 'lots', label: t('Lots') },
            { value: 'money', label: t('Money') },
          ]}
        />
      </div>
      {body}
    </div>
  );
}
