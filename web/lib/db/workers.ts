import { sb } from '@/lib/supabase/client';
import {
  parseWorker,
  parseWorkerPrivate,
  workerToRow,
  type Worker,
  type WorkerPrivate,
} from '@/lib/types';

/** Ported from app/lib/data/workers_repo.dart. */

export async function allWorkers(): Promise<Worker[]> {
  const { data, error } = await sb.from('workers').select('*').order('full_name');
  if (error) throw error;
  return (data ?? []).map(parseWorker);
}

export async function upsertWorker(w: Worker, priv?: WorkerPrivate | null): Promise<void> {
  const { error } = await sb.from('workers').upsert(workerToRow(w));
  if (error) throw error;
  if (priv) {
    // Only write provided fields, so a blank form field never wipes a value.
    const map: Record<string, any> = { worker_id: w.id };
    if (priv.altMobile) map.alt_mobile = priv.altMobile;
    if (priv.aadhaar) map.aadhaar = priv.aadhaar;
    if (Object.keys(priv.rates).length) map.rates = priv.rates;
    if (Object.keys(map).length > 1) {
      const { error: e2 } = await sb.from('worker_private').upsert(map);
      if (e2) throw e2;
    }
  }
}

export async function workerPrivate(workerId: string): Promise<WorkerPrivate | null> {
  const { data } = await sb.from('worker_private').select('*').eq('worker_id', workerId).maybeSingle();
  return data ? parseWorkerPrivate(data) : null;
}

export async function removeWorker(id: string): Promise<void> {
  const { error } = await sb.from('workers').delete().eq('id', id);
  if (error) throw error;
}
