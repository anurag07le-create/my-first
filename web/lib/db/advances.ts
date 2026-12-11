import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';

/** Ported from app/lib/data/advances_repo.dart. */

async function add(workerId: string, amount: number, kind: 'given' | 'repaid', note: string | null) {
  const { error } = await sb.from('advances').insert({
    workshop_id: await workshopId(),
    worker_id: workerId,
    amount,
    kind,
    note,
    created_by: await currentUid(),
  });
  if (error) throw error;
}

export function giveAdvance(workerId: string, amount: number, note: string | null) {
  return add(workerId, amount, 'given', note);
}
export function repayAdvance(workerId: string, amount: number, note: string | null) {
  return add(workerId, amount, 'repaid', note);
}
