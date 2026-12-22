import { sb } from '@/lib/supabase/client';
import { parseWorkshop, type Workshop } from '@/lib/types';

let _wsId: string | null = null;

/** The single workshop id, cached (mirrors LotsRepo.workshopId). */
export async function workshopId(): Promise<string> {
  if (_wsId) return _wsId;
  const { data } = await sb.from('workshops').select('id').limit(1).maybeSingle();
  const id = (data?.id as string) ?? '';
  if (id) _wsId = id;
  return id;
}

export async function getWorkshop(): Promise<Workshop | null> {
  const { data } = await sb.from('workshops').select('*').limit(1).maybeSingle();
  return data ? parseWorkshop(data) : null;
}

export async function setWorkshopName(id: string, name: string): Promise<void> {
  const { error } = await sb.from('workshops').update({ name }).eq('id', id);
  if (error) throw error;
}

export async function setMaxActiveLots(id: string, max: number): Promise<void> {
  const { error } = await sb.from('workshops').update({ max_active_lots: max }).eq('id', id);
  if (error) throw error;
}
