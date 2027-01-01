import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';

const ints = (v: unknown): Record<string, number> => {
  const out: Record<string, number> = {};
  if (v && typeof v === 'object') {
    for (const [k, val] of Object.entries(v as Record<string, unknown>)) out[k] = Number(val) || 0;
  }
  return out;
};
const sum = (m: Record<string, number>) => Object.values(m).reduce((a, b) => a + b, 0);
const today = () => new Date().toISOString().slice(0, 10);

/** One jobber leg of a handwork challan (embroidery, then handwork, …). */
export interface HandworkLeg {
  jobber: string;
  workType: string;
  given: Record<string, number>;
  received: Record<string, number>;
  rate: number | null;
  dateOut: string | null;
  receivedAt: string | null;
  givenTotal: number;
  receivedTotal: number;
  isReceived: boolean;
}

/** A standalone handwork challan: design-based, a chain of jobber legs,
 *  links automatically to a shop challan with the same design number.
 *  Reference-only — never affects pay. */
export interface OutsideWork {
  id: string;
  lotId: string | null;
  designNo: string;
  party: string;
  workType: string;
  note: string | null;
  createdAt: string | null;
  legs: HandworkLeg[]; // the jobber chain (or a single legacy leg)
  closed: boolean;
  currentLeg: HandworkLeg | null;
  isClosed: boolean;
  isOut: boolean; // out at the current jobber
  awaitingNext: boolean; // received, awaiting forward/complete
  givenTotal: number;
  receivedTotal: number;
}

function parseLeg(r: Record<string, any>): HandworkLeg {
  const given = ints(r.given);
  const received = ints(r.received);
  return {
    jobber: r.jobber ?? '',
    workType: r.work_type ?? '',
    given,
    received,
    rate: r.rate == null ? null : Number(r.rate),
    dateOut: r.date_out ?? null,
    receivedAt: r.received_at ?? null,
    givenTotal: sum(given),
    receivedTotal: sum(received),
    isReceived: r.received_at != null,
  };
}

export function legToDb(l: {
  jobber: string;
  workType: string;
  given: Record<string, number>;
  received: Record<string, number>;
  rate: number | null;
  dateOut: string | null;
  receivedAt: string | null;
}): Record<string, any> {
  return {
    jobber: l.jobber,
    work_type: l.workType,
    given: l.given,
    received: l.received,
    rate: l.rate,
    date_out: l.dateOut,
    received_at: l.receivedAt,
  };
}

export function parseOutsideWork(r: Record<string, any>): OutsideWork {
  const rawLegs: any[] = Array.isArray(r.legs) ? r.legs : [];
  const legs: HandworkLeg[] = rawLegs.length
    ? rawLegs.map(parseLeg)
    : [
        parseLeg({
          jobber: r.party,
          work_type: r.work_type,
          given: r.given,
          received: r.received,
          rate: r.rate,
          date_out: r.date_out,
          received_at: r.received_at,
        }),
      ];
  const closed = !!r.closed || (rawLegs.length === 0 && r.received_at != null);
  const currentLeg = legs.length ? legs[legs.length - 1] : null;
  return {
    id: r.id,
    lotId: r.lot_id ?? null,
    designNo: r.design_no ?? '',
    party: r.party ?? '',
    workType: r.work_type ?? '',
    note: r.note ?? null,
    createdAt: r.created_at ?? null,
    legs,
    closed,
    currentLeg,
    isClosed: closed,
    isOut: !closed && !!currentLeg && !currentLeg.isReceived,
    awaitingNext: !closed && !!currentLeg && currentLeg.isReceived,
    givenTotal: legs[0]?.givenTotal ?? 0,
    receivedTotal: currentLeg?.receivedTotal ?? 0,
  };
}

/** All handwork challans, newest first (standalone module). */
export async function listHandwork(): Promise<OutsideWork[]> {
  const { data, error } = await sb
    .from('outside_work')
    .select('*')
    .order('created_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parseOutsideWork);
}

/** Create a handwork challan with its first jobber leg. */
export async function createHandwork(input: {
  designNo?: string;
  challanId?: string | null;
  jobber: string;
  workType?: string;
  given: Record<string, number>;
  rate?: number | null;
  note?: string | null;
  dateOut?: string | null;
}): Promise<void> {
  const out = input.dateOut ?? today();
  const leg = {
    jobber: input.jobber,
    work_type: input.workType ?? '',
    given: input.given,
    received: {},
    rate: input.rate ?? null,
    date_out: out,
    received_at: null,
  };
  const { error } = await sb.from('outside_work').insert({
    workshop_id: await workshopId(),
    challan_id: input.challanId ?? null,
    design_no: input.designNo ?? '',
    party: input.jobber, // mirror leg 1 for back-compat
    work_type: input.workType ?? '',
    given: input.given,
    rate: input.rate ?? null,
    note: input.note ?? null,
    date_out: out,
    legs: [leg],
    closed: false,
    created_by: await currentUid(),
  });
  if (error) throw error;
}

/** Replace the legs chain; optionally mark the whole challan complete. */
export async function updateHandworkLegs(
  id: string,
  legs: Record<string, any>[],
  closed?: boolean,
): Promise<void> {
  const upd: Record<string, any> = { legs };
  if (closed != null) upd.closed = closed;
  const { error } = await sb.from('outside_work').update(upd).eq('id', id);
  if (error) throw error;
}

export async function deleteOutsideWork(id: string): Promise<void> {
  const { error } = await sb.from('outside_work').delete().eq('id', id);
  if (error) throw error;
}

/** design number -> shop challan numbers that share it (for the automatic link). */
export async function challanNosByDesign(): Promise<Record<string, string[]>> {
  const { data, error } = await sb
    .from('raw_challan')
    .select('challan_no, design_no')
    .is('deleted_at', null);
  if (error) throw error;
  const map: Record<string, string[]> = {};
  for (const r of (data ?? []) as any[]) {
    const d = (r.design_no ?? '').trim();
    if (!d || !r.challan_no) continue;
    (map[d] ||= []).push(r.challan_no);
  }
  return map;
}
