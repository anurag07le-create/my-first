import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';

const today = () => new Date().toISOString().slice(0, 10);

export interface DupattaStock {
  id: string;
  designNo: string;
  colour: string;
  pieces: number;
  note: string | null;
  createdAt: string | null;
}
export interface DupattaDying {
  id: string;
  dyer: string;
  designNo: string;
  colour: string;
  piecesSent: number;
  piecesReceived: number | null;
  dateOut: string | null;
  receivedAt: string | null;
  isReceived: boolean;
}
export interface DupattaAttach {
  id: string;
  challanId: string | null;
  lotId: string | null;
  designNo: string;
  pieces: number;
}

const num = (v: unknown) => Number(v) || 0;

export function parseStock(r: Record<string, any>): DupattaStock {
  return {
    id: r.id,
    designNo: r.design_no ?? '',
    colour: r.colour ?? '',
    pieces: num(r.pieces),
    note: r.note ?? null,
    createdAt: r.created_at ?? null,
  };
}
export function parseDying(r: Record<string, any>): DupattaDying {
  return {
    id: r.id,
    dyer: r.dyer ?? '',
    designNo: r.design_no ?? '',
    colour: r.colour ?? '',
    piecesSent: num(r.pieces_sent),
    piecesReceived: r.pieces_received == null ? null : num(r.pieces_received),
    dateOut: r.date_out ?? null,
    receivedAt: r.received_at ?? null,
    isReceived: r.received_at != null,
  };
}
export function parseAttach(r: Record<string, any>): DupattaAttach {
  return {
    id: r.id,
    challanId: r.challan_id ?? null,
    lotId: r.lot_id ?? null,
    designNo: r.design_no ?? '',
    pieces: num(r.pieces),
  };
}

// ----- stock -----
export async function listDupattaStock(): Promise<DupattaStock[]> {
  const { data, error } = await sb.from('dupatta_stock').select('*').order('created_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parseStock);
}
export async function addDupattaStock(input: {
  designNo?: string;
  colour?: string;
  pieces: number;
  note?: string | null;
}): Promise<void> {
  const { error } = await sb.from('dupatta_stock').insert({
    workshop_id: await workshopId(),
    design_no: input.designNo ?? '',
    colour: input.colour ?? '',
    pieces: input.pieces,
    note: input.note ?? null,
    created_by: await currentUid(),
  });
  if (error) throw error;
}
export async function deleteDupattaStock(id: string): Promise<void> {
  const { error } = await sb.from('dupatta_stock').delete().eq('id', id);
  if (error) throw error;
}

// ----- dying -----
export async function listDupattaDying(): Promise<DupattaDying[]> {
  const { data, error } = await sb.from('dupatta_dying').select('*').order('created_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parseDying);
}
export async function createDupattaDying(input: {
  dyer: string;
  designNo?: string;
  colour?: string;
  piecesSent: number;
  note?: string | null;
}): Promise<void> {
  const { error } = await sb.from('dupatta_dying').insert({
    workshop_id: await workshopId(),
    dyer: input.dyer,
    design_no: input.designNo ?? '',
    colour: input.colour ?? '',
    pieces_sent: input.piecesSent,
    date_out: today(),
    note: input.note ?? null,
    created_by: await currentUid(),
  });
  if (error) throw error;
}
export async function receiveDupattaDying(id: string, piecesReceived: number): Promise<void> {
  const { error } = await sb
    .from('dupatta_dying')
    .update({ pieces_received: piecesReceived, received_at: today() })
    .eq('id', id);
  if (error) throw error;
}
export async function deleteDupattaDying(id: string): Promise<void> {
  const { error } = await sb.from('dupatta_dying').delete().eq('id', id);
  if (error) throw error;
}

// ----- attach -----
export async function listDupattaAttach(): Promise<DupattaAttach[]> {
  const { data, error } = await sb.from('dupatta_attach').select('*').order('created_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parseAttach);
}
export interface DupattaEligibleChallan {
  id: string;
  challanNo: string;
  designNo: string;
  lotId: string | null;
  closed: boolean;
  chDate: string | null;
}
/** Shop challans eligible for dupatta attachment (factory lot in production or
 *  ~45 days after; outside/pending challans 15+ days old). */
export async function listDupattaEligibleChallans(): Promise<DupattaEligibleChallan[]> {
  const { data, error } = await sb
    .from('raw_challan')
    .select('id, challan_no, design_no, lot_id, closed, ch_date, job_type')
    .is('deleted_at', null)
    .order('ch_date', { ascending: false });
  if (error) throw error;
  const now = Date.now();
  const days = (d: string | null) => (d ? Math.floor((now - new Date(d).getTime()) / 86400000) : 0);
  return (data ?? [])
    .filter((r: any) => {
      const dd = days(r.ch_date);
      if (r.lot_id) return !r.closed || dd <= 45;
      return dd >= 15;
    })
    .map((r: any) => ({
      id: r.id,
      challanNo: r.challan_no ?? '',
      designNo: r.design_no ?? '',
      lotId: r.lot_id ?? null,
      closed: !!r.closed,
      chDate: r.ch_date ?? null,
    }));
}

export async function createDupattaAttach(input: {
  challanId?: string | null;
  lotId?: string | null;
  designNo?: string;
  pieces: number;
}): Promise<void> {
  const { error } = await sb.from('dupatta_attach').insert({
    workshop_id: await workshopId(),
    challan_id: input.challanId ?? null,
    lot_id: input.lotId ?? null,
    design_no: input.designNo ?? '',
    pieces: input.pieces,
    created_by: await currentUid(),
  });
  if (error) throw error;
}
