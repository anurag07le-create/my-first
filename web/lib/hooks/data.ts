'use client';

import { useMemo } from 'react';
import { useRealtimeList, useQuery } from '@/lib/hooks/useRealtime';
import { computeDues } from '@/lib/db/payments';
import { lotGroups } from '@/lib/db/lots';
import { workerPrivate } from '@/lib/db/workers';
import { getWorkshop } from '@/lib/db/workshop';
import { getShopSettings } from '@/lib/db/shop';
import {
  parseExpense,
  parseFabricType,
  parseRawChallan,
  parseRawChallanLine,
  parseRawInward,
  parseRawJobber,
  parseRawLot,
  type Expense,
  type FabricType,
  type RawChallan,
  type RawChallanLine,
  type RawInward,
  type RawJobber,
  type RawLot,
} from '@/lib/shopTypes';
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

/** Every line a worker is assigned to (stitching / trimming / packing). */
export function useWorkerLines(workerId?: string) {
  return useRealtimeList<LotLine>({
    table: 'lot_lines',
    parse: parseLotLine,
    where: (x) => !!workerId && (x.jobberId === workerId || x.trimmerId === workerId || x.packerId === workerId),
    enabled: !!workerId,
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

// ------------------------------- Shop (raw material) ------------------------
export function useFabricTypes() {
  return useRealtimeList<FabricType>({
    table: 'fabric_types',
    parse: parseFabricType,
    order: { column: 'name', ascending: true },
  });
}
export function useRawJobbers() {
  return useRealtimeList<RawJobber>({
    table: 'raw_jobbers',
    parse: parseRawJobber,
    order: { column: 'name', ascending: true },
  });
}
export function useRawInward() {
  return useRealtimeList<RawInward>({
    table: 'raw_inward',
    notDeleted: true,
    parse: parseRawInward,
    order: { column: 'inw_date', ascending: false },
  });
}
export function useRawLots() {
  return useRealtimeList<RawLot>({
    table: 'raw_lots',
    notDeleted: true,
    parse: parseRawLot,
    order: { column: 'id', ascending: true },
  });
}
export function useRawChallan() {
  return useRealtimeList<RawChallan>({
    table: 'raw_challan',
    notDeleted: true,
    parse: parseRawChallan,
    order: { column: 'ch_date', ascending: false },
  });
}
export function useRawChallanLines() {
  return useRealtimeList<RawChallanLine>({
    table: 'raw_challan_line',
    notDeleted: true,
    parse: parseRawChallanLine,
    order: { column: 'id', ascending: true },
  });
}
export function useShopSettings() {
  return useQuery(() => getShopSettings(), []);
}

/** raw_lot_id -> metres used across all challan lines (for lot balances). */
export function useUsedByLot(): Record<string, number> {
  const { data } = useRawChallanLines();
  return useMemo(() => {
    const m: Record<string, number> = {};
    for (const l of data) if (l.rawLotId) m[l.rawLotId] = (m[l.rawLotId] ?? 0) + l.metresUsed;
    return m;
  }, [data]);
}

// --------------------------------- Expenses (admin) -------------------------
export function useExpenses() {
  return useRealtimeList<Expense>({
    table: 'expenses',
    parse: parseExpense,
    order: { column: 'spent_on', ascending: false },
  });
}
