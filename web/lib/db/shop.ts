import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';
import { uploadFile, newUuid } from '@/lib/db/storage';
import {
  parseShopSettings,
  type FabricCat,
  type JobType,
  type ShopSettings,
} from '@/lib/shopTypes';

/** Private bucket for stock-inward photos. */
export const RAW_PHOTOS_BUCKET = 'raw-photos';

const nowIso = () => new Date().toISOString();

/** Parse a free-text "lumps in metres" box into a number array, e.g.
 *  "85, 86 99.75" → [85, 86, 99.75]. metres = the sum. */
export function parseLumps(raw: string): number[] {
  const m = `${raw}`.match(/\d+(\.\d+)?/g);
  return m ? m.map((s) => Number(s)).filter((n) => Number.isFinite(n) && n > 0) : [];
}
export const sumLumps = (raw: string) => parseLumps(raw).reduce((a, b) => a + b, 0);

// ------------------------------- fabric types -------------------------------
export async function addFabricType(name: string, cat: FabricCat): Promise<void> {
  const { error } = await sb
    .from('fabric_types')
    .insert({ workshop_id: await workshopId(), name: name.trim(), cat });
  if (error) throw error;
}
export async function removeFabricType(id: string): Promise<void> {
  const { error } = await sb.from('fabric_types').delete().eq('id', id);
  if (error) throw error;
}

// --------------------------------- jobbers ----------------------------------
export async function addRawJobber(name: string, gst: string, mobile: string): Promise<void> {
  const { error } = await sb
    .from('raw_jobbers')
    .insert({ workshop_id: await workshopId(), name: name.trim(), gst: gst.trim(), mobile: mobile.trim() });
  if (error) throw error;
}
export async function removeRawJobber(id: string): Promise<void> {
  const { error } = await sb.from('raw_jobbers').delete().eq('id', id);
  if (error) throw error;
}

// ------------------------------- stock inward -------------------------------
export interface InwardColourDraft {
  colour: string;
  rolls: number[];
  metres: number;
}
export interface InwardDraft {
  inwDate: string; // yyyy-mm-dd
  party: string;
  partyChallanNo: string;
  partyBillNo: string;
  billDate: string | null;
  fabricTypeId: string;
  photo?: Blob | null;
  colours: InwardColourDraft[];
}

/** Create one raw_inward + one raw_lots row per colour. */
export async function createInward(d: InwardDraft): Promise<string> {
  const ws = await workshopId();
  let photoPath: string | null = null;
  if (d.photo) {
    photoPath = await uploadFile(RAW_PHOTOS_BUCKET, d.photo, `${ws}/${newUuid()}.jpg`);
  }
  const { data: inw, error } = await sb
    .from('raw_inward')
    .insert({
      workshop_id: ws,
      inw_date: d.inwDate,
      party: d.party.trim(),
      party_challan_no: d.partyChallanNo.trim(),
      party_bill_no: d.partyBillNo.trim(),
      bill_date: d.billDate || null,
      fabric_type_id: d.fabricTypeId,
      photo_url: photoPath,
      created_by: await currentUid(),
    })
    .select('id')
    .single();
  if (error) throw error;
  const inwardId = inw.id as string;

  const rows = d.colours
    .filter((c) => c.colour.trim() && c.rolls.length)
    .map((c) => ({
      inward_id: inwardId,
      workshop_id: ws,
      colour: c.colour.trim(),
      metres: c.metres,
      rolls: c.rolls,
    }));
  if (rows.length) {
    const { error: lErr } = await sb.from('raw_lots').insert(rows);
    if (lErr) throw lErr;
  }
  return inwardId;
}

export async function deleteInward(id: string): Promise<void> {
  const { error } = await sb.from('raw_inward').delete().eq('id', id);
  if (error) throw error;
}

// ------------------------------- stock challan ------------------------------
export interface ChallanLineDraft {
  rawLotId: string;
  colour: string;
  cat: FabricCat;
  metresUsed: number;
  metresPerPiece: number;
  sizes: number[]; // [M, L, XL, XXL]
  pieces: number;
  leftM: number;
}
export interface ChallanDraft {
  jobType: JobType;
  chDate: string;
  designNo: string;
  challanNo: string;
  returnDate: string | null;
  cuttingType: string;
  jobberId: string | null;
  lengthInch: number | null;
  astar: string;
  topCut: number | null; // per-piece metres used for top (default 1.40)
  bottomCut: number | null; // per-piece metres used for bottom (default 1.45)
  lines: ChallanLineDraft[];
}

/** Max factory_lot_no in this workshop + 1 (first = 1). */
export async function nextFactoryLotNo(): Promise<number> {
  const ws = await workshopId();
  const { data } = await sb
    .from('raw_challan')
    .select('factory_lot_no')
    .eq('workshop_id', ws)
    .not('factory_lot_no', 'is', null)
    .order('factory_lot_no', { ascending: false })
    .limit(1)
    .maybeSingle();
  const max = data?.factory_lot_no ? Number(data.factory_lot_no) : 0;
  return max + 1;
}

/** Create a raw_challan + one raw_challan_line per colour. */
export async function createChallan(d: ChallanDraft): Promise<string> {
  const ws = await workshopId();
  const factoryLotNo = d.jobType === 'factory' ? await nextFactoryLotNo() : null;
  const { data: ch, error } = await sb
    .from('raw_challan')
    .insert({
      workshop_id: ws,
      challan_no: d.challanNo.trim(),
      design_no: d.designNo.trim(),
      ch_date: d.chDate,
      return_date: d.returnDate || null,
      job_type: d.jobType,
      cutting_type: d.cuttingType.trim(),
      jobber_id: d.jobberId,
      top_cut: d.topCut,
      bottom_cut: d.bottomCut,
      astar: d.astar.trim(),
      length_inch: d.lengthInch,
      factory_lot_no: factoryLotNo,
      created_by: await currentUid(),
    })
    .select('id')
    .single();
  if (error) throw error;
  const challanId = ch.id as string;

  const rows = d.lines.map((l) => ({
    challan_id: challanId,
    raw_lot_id: l.rawLotId,
    workshop_id: ws,
    colour: l.colour,
    cat: l.cat,
    metres_used: l.metresUsed,
    metres_per_piece: l.metresPerPiece,
    sizes: l.sizes,
    pieces: l.pieces,
    left_m: l.leftM,
  }));
  if (rows.length) {
    const { error: lErr } = await sb.from('raw_challan_line').insert(rows);
    if (lErr) throw lErr;
  }
  return challanId;
}

export async function deleteChallan(id: string): Promise<void> {
  const { error } = await sb.from('raw_challan').delete().eq('id', id);
  if (error) throw error;
}

// ------------------------------- receive goods ------------------------------
export interface ReceiveLine {
  lineId: string;
  recvSizes: number[]; // [M, L, XL, XXL]
}
/** Record received goods for an outside challan: per-line recv_sizes, the
 *  challan's recv date/note, and a factory_lot_no (max+1) if it has none yet. */
export async function receiveChallan(
  challanId: string,
  lines: ReceiveLine[],
  recvDate: string,
  recvNote: string,
  hasFactoryLotNo: boolean,
): Promise<void> {
  for (const l of lines) {
    const { error } = await sb
      .from('raw_challan_line')
      .update({ recv_sizes: l.recvSizes })
      .eq('id', l.lineId);
    if (error) throw error;
  }
  const upd: Record<string, any> = { recv_date: recvDate, recv_note: recvNote.trim() };
  if (!hasFactoryLotNo) upd.factory_lot_no = await nextFactoryLotNo();
  const { error } = await sb.from('raw_challan').update(upd).eq('id', challanId);
  if (error) throw error;
}

// ------------------------------- shop settings ------------------------------
export async function getShopSettings(): Promise<ShopSettings | null> {
  const { data } = await sb.from('shop_settings').select('*').limit(1).maybeSingle();
  return data ? parseShopSettings(data) : null;
}
export async function upsertShopSettings(s: {
  firm: string;
  address: string;
  firmGst: string;
  firmMobile: string;
  terms: string;
}): Promise<void> {
  const ws = await workshopId();
  const { error } = await sb.from('shop_settings').upsert(
    {
      workshop_id: ws,
      firm: s.firm.trim(),
      address: s.address.trim(),
      firm_gst: s.firmGst.trim(),
      firm_mobile: s.firmMobile.trim(),
      terms: s.terms,
    },
    { onConflict: 'workshop_id' },
  );
  if (error) throw error;
}

export { nowIso };
