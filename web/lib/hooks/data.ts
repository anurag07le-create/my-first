'use client';

import { useMemo } from 'react';
import { useRealtimeList, useQuery } from '@/lib/hooks/useRealtime';
import { computeDues } from '@/lib/db/payments';
import { lotGroups } from '@/lib/db/lots';
import { workerPrivate } from '@/lib/db/workers';
import { getWorkshop } from '@/lib/db/workshop';
import {
  advanceSigned,
  parseActivity,
  parseAdvance,
  parseLot,
  parseLotLine,
  parsePattern,
  parseWorker,
  type Advance,
  type ActivityEvent,
  type Lot,
  type LotLine,
  type RatePattern,
  type Worker,
} from '@/lib/types';

export function useLots() {
  return useRealtimeList<Lot>({
    table: 'lots',
    parse: parseLot,
    order: { column: 'lot_no', ascending: false },
  });
}

export function useWorkers() {
  return useRealtimeList<Worker>({
    table: 'workers',
    parse: parseWorker,
    order: { column: 'full_name', ascending: true },
  });
}

export function usePatterns() {
  return useRealtimeList<RatePattern>({
    table: 'patterns',
    parse: parsePattern,
    order: { column: 'name', ascending: true },
  });
}

export function useLotLines(lotId?: string) {
  return useRealtimeList<LotLine>({
    table: 'lot_lines',
    parse: parseLotLine,
    order: { column: 'idx', ascending: true },
    eq: lotId ? { column: 'lot_id', value: lotId } : undefined,
    enabled: !!lotId,
  });
}

export function useLotActivity(lotId?: string) {
  return useRealtimeList<ActivityEvent>({
    table: 'activity_log',
    parse: parseActivity,
    order: { column: 'created_at', ascending: false },
    eq: lotId ? { column: 'lot_id', value: lotId } : undefined,
    enabled: !!lotId,
  });
}

/** Lines across all lots submitted by a worker and awaiting admin approval. */
export function usePendingLines() {
  return useRealtimeList<LotLine>({
    table: 'lot_lines',
    parse: parseLotLine,
    where: (x) => x.isPending,
  });
}

export function useAdvances() {
  return useRealtimeList<Advance>({
    table: 'advances',
    parse: parseAdvance,
    order: { column: 'created_at', ascending: false },
  });
}

/** worker id -> outstanding advance balance (given - repaid). */
export function useAdvanceBalances(): Record<string, number> {
  const { data } = useAdvances();
  return useMemo(() => {
    const m: Record<string, number> = {};
    for (const a of data) m[a.workerId] = (m[a.workerId] ?? 0) + advanceSigned(a);
    return m;
  }, [data]);
}

/** id -> worker map for name lookups. */
export function useWorkerMap(): Record<string, Worker> {
  const { data } = useWorkers();
  return useMemo(() => {
    const m: Record<string, Worker> = {};
    for (const w of data) m[w.id] = w;
    return m;
  }, [data]);
}

export function useLotGroups(lotId?: string) {
  return useQuery(() => (lotId ? lotGroups(lotId) : Promise.resolve([])), [lotId], !!lotId);
}

export function useWorkerPrivate(workerId?: string) {
  return useQuery(
    () => (workerId ? workerPrivate(workerId) : Promise.resolve(null)),
    [workerId],
    !!workerId,
  );
}

export function useWorkshop() {
  return useQuery(() => getWorkshop(), []);
}

/** Dues (admin). Reload after recording a payment. */
export function useDues() {
  return useQuery(() => computeDues(), []);
}
