import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';

/** An outside / handwork job challan against a lot (embroidery, handwork,
 *  computer work, accessories). Reference-only — never affects pay. */
export interface OutsideWork {
  id: string;
  lotId: string | null; // optional legacy link to a factory lot
  designNo: string; // design number for this handwork challan
  party: string;
  workType: string;
  given: Record<string, number>; // colour -> pieces issued
  received: Record<string, number>; // colour -> pieces returned
  rate: number | null; // reference only
  note: string | null;
  dateOut: string | null;
  receivedAt: string | null;
  createdAt: string | null;
  givenTotal: number;
  receivedTotal: number;
  isReceived: boolean;
  isClosed: boolean;
}

const ints = (v: unknown): Record<string, number> => {
  const out: Record<string, number> = {};
  if (v && typeof v === 'object') {
    for (const [k, val] of Object.entries(v as Record<string, unknown>)) out[k] = Number(val) || 0;
  }
  return out;
};
const sum = (m: Record<string, number>) => Object.values(m).reduce((a, b) => a + b, 0);
const today = () => new Date().toISOString().slice(0, 10);

export function parseOutsideWork(r: Record<string, any>): OutsideWork {
  const given = ints(r.given);
  const received = ints(r.received);
  return {
    id: r.id,
    lotId: r.lot_id ?? null,
    designNo: r.design_no ?? '',
    party: r.party ?? '',
    workType: r.work_type ?? '',
    given,
    received,
    rate: r.rate == null ? null : Number(r.rate),
    note: r.note ?? null,
    dateOut: r.date_out ?? null,
    receivedAt: r.received_at ?? null,
    createdAt: r.created_at ?? null,
    givenTotal: sum(given),
    receivedTotal: sum(received),
    isReceived: r.received_at != null,
    isClosed: r.received_at != null,
  };
}

export async function outsideWorkForLot(lotId: string): Promise<OutsideWork[]> {
  const { data, error } = await sb
    .from('outside_work')
    .select('*')
    .eq('lot_id', lotId)
    .order('created_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parseOutsideWork);
}

/** All handwork / outside-job challans, newest first (standalone module). */
export async function listHandwork(): Promise<OutsideWork[]> {
  const { data, error } = await sb
    .from('outside_work')
    .select('*')
    .order('created_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parseOutsideWork);
}

export async function createOutsideWork(input: {
  lotId?: string | null;
  designNo?: string;
  party: string;
  workType?: string;
  given: Record<string, number>;
  rate?: number | null;
  note?: string | null;
  dateOut?: string | null;
}): Promise<void> {
  const { error } = await sb.from('outside_work').insert({
    workshop_id: await workshopId(),
    lot_id: input.lotId ?? null,
    design_no: input.designNo ?? '',
    party: input.party,
    work_type: input.workType ?? '',
    given: input.given,
    rate: input.rate ?? null,
    note: input.note ?? null,
    date_out: input.dateOut ?? today(),
    created_by: await currentUid(),
  });
  if (error) throw error;
}

export async function receiveOutsideWork(id: string, received: Record<string, number>): Promise<void> {
  const { error } = await sb
    .from('outside_work')
    .update({ received, received_at: today() })
    .eq('id', id);
  if (error) throw error;
}

export async function deleteOutsideWork(id: string): Promise<void> {
  const { error } = await sb.from('outside_work').delete().eq('id', id);
  if (error) throw error;
}
