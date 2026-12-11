import { sb } from '@/lib/supabase/client';

const PAGE = 1000;

/**
 * Reads an entire table, paging with .range() so the PostgREST 1000-row cap
 * can't silently truncate results. Throws on any error.
 * Pass `order` for a stable order across pages (default: by id).
 */
export async function fetchAll(
  table: string,
  cols = '*',
  order: { column: string; ascending?: boolean } = { column: 'id' },
): Promise<Record<string, any>[]> {
  const out: Record<string, any>[] = [];
  for (let from = 0; ; from += PAGE) {
    let q = sb.from(table).select(cols);
    q = q.order(order.column, { ascending: order.ascending ?? true });
    const { data, error } = await q.range(from, from + PAGE - 1);
    if (error) throw error;
    const rows = (data ?? []) as unknown as Record<string, any>[];
    out.push(...rows);
    if (rows.length < PAGE) break;
  }
  return out;
}
