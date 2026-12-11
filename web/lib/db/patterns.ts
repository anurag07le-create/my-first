import { sb } from '@/lib/supabase/client';
import { patternToRow, type RatePattern } from '@/lib/types';

/** Ported from app/lib/data/patterns_repo.dart. */

export async function upsertPattern(p: RatePattern): Promise<void> {
  const { error } = await sb.from('patterns').upsert(patternToRow(p));
  if (error) throw error;
}

export async function removePattern(id: string): Promise<void> {
  const { error } = await sb.from('patterns').delete().eq('id', id);
  if (error) throw error;
}
