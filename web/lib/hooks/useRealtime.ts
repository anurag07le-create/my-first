'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { sb } from '@/lib/supabase/client';

interface ListOpts<T> {
  table: string;
  parse: (row: Record<string, any>) => T;
  order?: { column: string; ascending?: boolean };
  /** PostgREST filter, e.g. `lot_id=eq.<id>` (also applied to the query). */
  eq?: { column: string; value: string };
  /** Hide soft-deleted rows (`deleted_at is null`). */
  notDeleted?: boolean;
  /** client-side filter applied after fetch (e.g. only pending lines). */
  where?: (item: T) => boolean;
  /** disable until true (e.g. waiting for an id). */
  enabled?: boolean;
}

/**
 * Initial fetch + live refetch on any change to the table, mirroring the
 * Flutter `.stream()` providers. Re-fetches the full ordered list on change
 * (snapshot semantics), which is simple and correct at this app's scale.
 */
export function useRealtimeList<T>(opts: ListOpts<T>) {
  const { table, parse, order, eq, notDeleted, where, enabled = true } = opts;
  const [data, setData] = useState<T[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const whereRef = useRef(where);
  whereRef.current = where;
  const parseRef = useRef(parse);
  parseRef.current = parse;
  // Monotonic request token: only the newest fetch may write state, so a late
  // response for an old `eq.value` can't overwrite newer data.
  const reqRef = useRef(0);

  const fetchNow = useCallback(async () => {
    const token = ++reqRef.current;
    try {
      // Page with .range() so PostgREST's 1000-row cap can't truncate the list.
      const PAGE = 1000;
      const rows: Record<string, any>[] = [];
      for (let from = 0; ; from += PAGE) {
        let q = sb.from(table).select('*');
        if (eq) q = q.eq(eq.column, eq.value);
        if (notDeleted) q = q.is('deleted_at', null);
        if (order) q = q.order(order.column, { ascending: order.ascending ?? true });
        // stable tie-break so pages never overlap/skip rows
        if (!order || order.column !== 'id') q = q.order('id', { ascending: true });
        const { data: page, error: err } = await q.range(from, from + PAGE - 1);
        if (err) throw err;
        const got = (page ?? []) as Record<string, any>[];
        rows.push(...got);
        if (got.length < PAGE) break;
      }
      if (token !== reqRef.current) return;
      let list = rows.map(parseRef.current);
      if (whereRef.current) list = list.filter(whereRef.current);
      setData(list);
      setError(null);
    } catch (e: any) {
      if (token !== reqRef.current) return;
      setError(e?.message ?? 'Could not load data.');
    } finally {
      if (token === reqRef.current) setLoading(false);
    }
  }, [table, eq?.column, eq?.value, notDeleted, order?.column, order?.ascending]); // eslint-disable-line

  useEffect(() => {
    if (!enabled) {
      setLoading(false);
      return;
    }
    let alive = true;
    setLoading(true);
    fetchNow();

    const filter = eq ? `${eq.column}=eq.${eq.value}` : undefined;
    const channel = sb
      .channel(`rt:${table}:${eq?.value ?? 'all'}:${Math.random().toString(36).slice(2)}`)
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table, ...(filter ? { filter } : {}) },
        () => {
          if (alive) fetchNow();
        },
      )
      .subscribe((status) => {
        // Refetch once subscribed so events in the pre-subscribe gap aren't missed.
        if (status === 'SUBSCRIBED' && alive) fetchNow();
      });

    return () => {
      alive = false;
      sb.removeChannel(channel);
    };
  }, [enabled, table, eq?.column, eq?.value, fetchNow]); // eslint-disable-line

  return { data, loading, error, reload: fetchNow };
}

/** One-shot async query with manual reload (for dues, groups, private, etc.). */
export function useQuery<T>(fn: () => Promise<T>, deps: unknown[] = [], enabled = true) {
  const [data, setData] = useState<T | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const fnRef = useRef(fn);
  fnRef.current = fn;

  const reload = useCallback(async () => {
    setLoading(true);
    try {
      const r = await fnRef.current();
      setData(r);
      setError(null);
    } catch (e: any) {
      setError(e?.message ?? 'Could not load data.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    if (!enabled) {
      setLoading(false);
      return;
    }
    reload();
  }, [enabled, reload, ...deps]); // eslint-disable-line

  return { data, loading, error, reload };
}
