import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { workshopId } from '@/lib/db/workshop';
import { uploadFile, newUuid, BUCKETS } from '@/lib/db/storage';
import { asRates } from '@/lib/types';
import {
  parseCutPattern,
  parseRawChallan,
  parseRawChallanLine,
  parseRawInward,
  parseRawLot,
  parseShopSettings,
  type CutPattern,
  type FabricCat,
  type JobType,
  type RawChallan,
  type RawChallanLine,
  type RawInward,
  type RawLot,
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
export async function addFabricType(name: string, cat: FabricCat, avgCut?: number | null): Promise<void> {
  const { error } = await sb
    .from('fabric_types')
    .insert({ workshop_id: await workshopId(), name: name.trim(), cat, avg_cut: avgCut ?? null });
  if (error) throw error;
}
export async function setFabricAvgCut(id: string, avgCut: number | null): Promise<void> {
  const { error } = await sb.from('fabric_types').update({ avg_cut: avgCut }).eq('id', id);
  if (error) throw error;
}
export async function removeFabricType(id: string): Promise<void> {
  const { error } = await sb.from('fabric_types').delete().eq('id', id);
  if (error) throw error;
}

// ----- cut patterns -----
export async function listCutPatterns(): Promise<CutPattern[]> {
  const { data, error } = await sb.from('cut_patterns').select('*').order('name');
  if (error) throw error;
  return (data ?? []).map(parseCutPattern);
}
export async function addCutPattern(name: string, topCut: number | null, bottomCut: number | null): Promise<void> {
  const { error } = await sb
    .from('cut_patterns')
    .insert({ workshop_id: await workshopId(), name: name.trim(), top_cut: topCut, bottom_cut: bottomCut });
  if (error) throw error;
}
export async function deleteCutPattern(id: string): Promise<void> {
  const { error } = await sb.from('cut_patterns').delete().eq('id', id);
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
/** One fabric within a receipt — a receipt can carry Top AND Bottom together. */
export interface InwardBlock {
  fabricTypeId: string;
  colours: InwardColourDraft[];
}
export interface InwardDraft {
  inwDate: string; // yyyy-mm-dd
  party: string;
  partyChallanNo: string;
  partyBillNo: string;
  billDate: string | null;
  photo?: Blob | null;
  blocks: InwardBlock[];
}

/** Create one raw_inward per fabric block (sharing party/bill/date/photo), each
 *  with one raw_lots row per colour. Returns the first inward id. */
export async function createInward(d: InwardDraft): Promise<string> {
  const ws = await workshopId();
  let photoPath: string | null = null;
  if (d.photo) {
    photoPath = await uploadFile(RAW_PHOTOS_BUCKET, d.photo, `${ws}/${newUuid()}.jpg`);
  }
  const by = await currentUid();
  let firstId = '';
  for (const b of d.blocks) {
    const colours = b.colours.filter((c) => c.colour.trim() && c.rolls.length);
    if (!colours.length || !b.fabricTypeId) continue;
    const { data: inw, error } = await sb
      .from('raw_inward')
      .insert({
        workshop_id: ws,
        inw_date: d.inwDate,
        party: d.party.trim(),
        party_challan_no: d.partyChallanNo.trim(),
        party_bill_no: d.partyBillNo.trim(),
        bill_date: d.billDate || null,
        fabric_type_id: b.fabricTypeId,
        photo_url: photoPath,
        created_by: by,
      })
      .select('id')
      .single();
    if (error) throw error;
    const inwardId = inw.id as string;
    if (!firstId) firstId = inwardId;

    const rows = colours.map((c) => ({
      inward_id: inwardId,
      workshop_id: ws,
      colour: c.colour.trim(),
      metres: c.metres,
      rolls: c.rolls,
    }));
    const { error: lErr } = await sb.from('raw_lots').insert(rows);
    if (lErr) throw lErr;
  }
  return firstId;
}

/** Stamp (or clear) deleted_at on a receipt and its cloth lots. */
async function setInwardDeleted(id: string, deletedAt: string | null): Promise<void> {
  const { error } = await sb.from('raw_inward').update({ deleted_at: deletedAt }).eq('id', id);
  if (error) throw error;
  const { error: lErr } = await sb.from('raw_lots').update({ deleted_at: deletedAt }).eq('inward_id', id);
  if (lErr) throw lErr;
}

/** Soft delete — recoverable for 7 days (patch-038). */
export const deleteInward = (id: string) => setInwardDeleted(id, nowIso());
export const restoreInward = (id: string) => setInwardDeleted(id, null);

/** Oldest deleted_at still inside the 7-day recovery window. */
const restoreCutoff = () => new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString();

export interface DeletedInward {
  inward: RawInward;
  lots: RawLot[];
  deletedAt: Date;
}
/** Receipts deleted in the last 7 days, most recent first, with their lots. */
export async function deletedInwards(): Promise<DeletedInward[]> {
  const { data, error } = await sb
    .from('raw_inward')
    .select('*, lots:raw_lots(*)')
    .not('deleted_at', 'is', null)
    .gte('deleted_at', restoreCutoff())
    .order('deleted_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map((r) => ({
    inward: parseRawInward(r),
    lots: ((r.lots as Record<string, any>[] | null) ?? []).map(parseRawLot),
    deletedAt: new Date(r.deleted_at as string),
  }));
}

/** Edit a stock-inward receipt's header details (admin-only in the UI). */
export async function updateInward(
  id: string,
  d: { inwDate: string; party: string; partyChallanNo: string; partyBillNo: string; billDate: string | null },
): Promise<void> {
  const { error } = await sb
    .from('raw_inward')
    .update({
      inw_date: d.inwDate,
      party: d.party.trim() || null,
      party_challan_no: d.partyChallanNo.trim() || null,
      party_bill_no: d.partyBillNo.trim() || null,
      bill_date: d.billDate || null,
    })
    .eq('id', id);
  if (error) throw error;
}

/** Attach or replace the photo on an existing inward. Uploads the image to the
 *  'raw-photos' bucket and points raw_inward.photo_url at it. Mirrors the app's
 *  ShopRepo.setInwardPhoto. */
export async function updateInwardPhoto(inwardId: string, photo: Blob): Promise<string> {
  const path = `inward/${inwardId}-${Date.now()}.jpg`;
  const stored = await uploadFile(RAW_PHOTOS_BUCKET, photo, path);
  const { error } = await sb.from('raw_inward').update({ photo_url: stored }).eq('id', inwardId);
  if (error) throw error;
  return stored;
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
  challanPhoto?: Blob | null; // optional; stored on the challan (Factory: also the lot's photo once sent)
  sampleRequired?: boolean; // Factory: hold the lot in cutting until sample approved
  handworkId?: string | null; // optional link to a standalone handwork challan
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

/**
 * Create a Factory-side lot (lots + groups + lines) from the challan lines so
 * the cloth flows straight into the stitching workflow without re-entry.
 * Returns the new lot id (or null if it could not be created). Mirrors the
 * app's ShopRepo._createFactoryLot, incl. the duplicate challan/design retry.
 */
async function createFactoryLot(
  ws: string,
  challanNo: string,
  designNo: string,
  lines: ChallanLineDraft[],
  photoUrl: string,
  sampleRequired = false,
  masterId: string | null = null,
  patternTop: string | null = null,
  patternPant: string | null = null,
): Promise<string | null> {
  const colours: string[] = [];
  for (const l of lines) {
    if (l.colour && !colours.includes(l.colour)) colours.push(l.colour);
  }
  const cno = challanNo.trim() || 'SH';
  const dno = designNo.trim() || cno;

  // Copy each chosen pattern's rates (mirrors the app's _applyPatternRates) BEFORE the
  // insert, so they go in with the lot.
  const rates: Record<string, number> = {};
  const addRates = async (pid: string | null, garment: 'top' | 'pant') => {
    if (!pid) return;
    const { data } = await sb.from('patterns').select('rates').eq('id', pid).maybeSingle();
    const r = asRates(data?.rates);
    for (const dept of ['cut', 'stitch', 'trim', 'iron']) {
      const v = r[`${dept}_${garment}`];
      if (v != null && v > 0) rates[`${dept}_${garment}`] = v;
    }
  };
  await addRates(patternTop, 'top');
  await addRates(patternPant, 'pant');

  let lotId: string | null = null;
  for (let attempt = 0; attempt < 25; attempt++) {
    const suffix = attempt === 0 ? '' : `-S${attempt}`;
    const { data, error } = await sb
      .from('lots')
      .insert({
        workshop_id: ws,
        challan_no: `SH-${cno}${suffix}`,
        design_no: `${dno}${suffix}`,
        colours,
        photo_url: photoUrl,
        sample_required: sampleRequired,
        sample_status: sampleRequired ? 'pending' : 'none',
        ...(masterId ? { master_id: masterId } : {}),
        ...(patternTop ? { pattern_top: patternTop } : {}),
        ...(patternPant ? { pattern_pant: patternPant } : {}),
        ...(Object.keys(rates).length ? { rates } : {}),
      })
      .select('id')
      .single();
    if (!error) {
      lotId = data.id as string;
      break;
    }
    if ((error as any)?.code === '23505') continue; // dup challan/design — try a suffix
    throw error;
  }
  if (!lotId) return null;
  await insertLotGroups(lotId, lines);
  return lotId;
}

/** True when any lot_line of this lot has moved past stage 0 (production started). */
export async function lotInProduction(lotId: string): Promise<boolean> {
  const { data, error } = await sb.from('lot_lines').select('id').eq('lot_id', lotId).gt('stage', 0).limit(1);
  if (error) throw error;
  return (data ?? []).length > 0;
}

async function insertLotGroups(lotId: string, lines: ChallanLineDraft[]): Promise<void> {
  const sizeLabels = ['M', 'L', 'XL', 'XXL'];
  const groupByKey: Record<string, string> = {};
  let gi = 0;
  let lineIdx = 0;
  for (const l of lines) {
    const key = `${l.colour}|${l.cat}`;
    let groupId = groupByKey[key];
    if (!groupId) {
      const { data: g, error: gErr } = await sb
        .from('lot_groups')
        .insert({ lot_id: lotId, idx: gi++, colour: l.colour, type: l.cat === 'bottom' ? 'pant' : 'top' })
        .select('id')
        .single();
      if (gErr) throw gErr;
      groupId = g.id as string;
      groupByKey[key] = groupId;
    }
    const lineRows: Record<string, any>[] = [];
    for (let i = 0; i < 4; i++) {
      const qty = l.sizes[i] ?? 0;
      if (qty > 0) {
        lineRows.push({ lot_id: lotId, group_id: groupId, idx: lineIdx++, size: sizeLabels[i], qty, stage: 0 });
      }
    }
    if (lineRows.length) {
      const { error: lErr } = await sb.from('lot_lines').insert(lineRows);
      if (lErr) throw lErr;
    }
  }
}

/** Create a raw_challan + one raw_challan_line per colour. A blank challan no.
 *  draws the next number from the auto series (next_challan_no RPC). A Factory
 *  challan creates NO lot here — it waits (lot_id null) for sendToFactory. */
export async function createChallan(d: ChallanDraft): Promise<string> {
  const ws = await workshopId();
  const isFactory = d.jobType === 'factory';

  // Challan number: use the manual one if given, else the next in the series.
  let challanNo = d.challanNo.trim();
  if (!challanNo) {
    const { data: next, error: rpcErr } = await sb.rpc('next_challan_no', { p_ws: ws });
    if (rpcErr) throw rpcErr;
    challanNo = `${next ?? ''}`;
  }

  // An optional photo applies to both job types: upload it to the lot-photos
  // bucket and store its path on the challan (Factory also reuses it on the lot).
  let photoPath = '';
  if (d.challanPhoto) {
    photoPath = await uploadFile(BUCKETS.lot, d.challanPhoto, `challan/${Date.now()}.jpg`);
  }

  const factoryLotNo = isFactory ? await nextFactoryLotNo() : null;
  const { data: ch, error } = await sb
    .from('raw_challan')
    .insert({
      workshop_id: ws,
      challan_no: challanNo,
      design_no: d.designNo.trim(),
      ch_date: d.chDate,
      return_date: d.returnDate || null,
      job_type: d.jobType,
      cutting_type: d.cuttingType.trim() || null,
      jobber_id: isFactory ? null : d.jobberId,
      top_cut: d.topCut,
      bottom_cut: d.bottomCut,
      astar: d.astar.trim(),
      length_inch: d.lengthInch,
      factory_lot_no: factoryLotNo,
      photo_url: photoPath || null,
      sample_required: isFactory ? !!d.sampleRequired : false,
      handwork_id: isFactory ? null : d.handworkId ?? null,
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

/** Admin step: push a saved Factory challan into production. Creates the lot from
 *  the challan's lines with the chosen cutting master and rate patterns, then
 *  links it. The challan stays OPEN until that lot is completed — a DB trigger
 *  then closes it. Mirrors the app's ShopRepo.sendToFactory. */
export async function sendToFactory(
  challanId: string,
  masterId: string,
  patternTop: string | null,
  patternPant: string | null,
): Promise<void> {
  const ws = await workshopId();
  const { data: ch, error: cErr } = await sb
    .from('raw_challan')
    .select('job_type, lot_id, design_no, challan_no, photo_url, sample_required')
    .eq('id', challanId)
    .is('deleted_at', null)
    .single();
  if (cErr) throw cErr;
  // Any unassigned challan may be sent to the factory (an add-on assignment).
  if (ch.job_type === 'outside') throw new Error('This is an outside-work challan.');
  if (ch.lot_id) throw new Error('This challan has already been sent to the factory.');

  const { data: rows, error: lErr } = await sb
    .from('raw_challan_line')
    .select('*')
    .eq('challan_id', challanId)
    .is('deleted_at', null)
    .order('created_at', { ascending: true });
  if (lErr) throw lErr;
  const saved = (rows ?? []).map(parseRawChallanLine);
  if (!saved.length) throw new Error('A challan needs at least one cloth line.');
  // Tops first, then bottoms — the order the challan form builds them in.
  const lines: ChallanLineDraft[] = [
    ...saved.filter((l) => l.cat !== 'bottom'),
    ...saved.filter((l) => l.cat === 'bottom'),
  ].map((l) => ({
    rawLotId: l.rawLotId ?? '',
    colour: l.colour,
    cat: l.cat,
    metresUsed: l.metresUsed,
    metresPerPiece: l.metresPerPiece,
    sizes: l.sizes,
    pieces: l.pieces,
    leftM: l.leftM,
  }));

  const lotId = await createFactoryLot(
    ws,
    (ch.challan_no as string | null) ?? '',
    (ch.design_no as string | null) ?? '',
    lines,
    (ch.photo_url as string | null) ?? '',
    !!ch.sample_required,
    masterId,
    patternTop,
    patternPant,
  );
  if (!lotId) throw new Error('Could not create the factory lot. Please try again.');
  const { error: uErr } = await sb
    .from('raw_challan')
    .update({ lot_id: lotId, job_type: 'factory' })
    .eq('id', challanId);
  if (uErr) throw uErr;
}

/** Stamp (or clear) deleted_at on a challan and its cloth lines. */
async function setChallanDeleted(id: string, deletedAt: string | null): Promise<void> {
  const { error } = await sb.from('raw_challan').update({ deleted_at: deletedAt }).eq('id', id);
  if (error) throw error;
  const { error: lErr } = await sb.from('raw_challan_line').update({ deleted_at: deletedAt }).eq('challan_id', id);
  if (lErr) throw lErr;
}

/** Soft delete — recoverable for 7 days (patch-038). Frees the cloth it used. */
export const deleteChallan = (id: string) => setChallanDeleted(id, nowIso());
export const restoreChallan = (id: string) => setChallanDeleted(id, null);

export interface DeletedChallan {
  challan: RawChallan;
  lines: RawChallanLine[];
  deletedAt: Date;
}
/** Challans deleted in the last 7 days, most recent first, with their lines. */
export async function deletedChallans(): Promise<DeletedChallan[]> {
  const { data, error } = await sb
    .from('raw_challan')
    .select('*, lines:raw_challan_line(*)')
    .not('deleted_at', 'is', null)
    .gte('deleted_at', restoreCutoff())
    .order('deleted_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map((r) => ({
    challan: parseRawChallan(r),
    lines: ((r.lines as Record<string, any>[] | null) ?? []).map(parseRawChallanLine),
    deletedAt: new Date(r.deleted_at as string),
  }));
}

/** Edit a stock challan's header details (admin-only in the UI). Lines unchanged. */
export async function updateChallan(
  id: string,
  d: {
    challanNo: string;
    designNo: string;
    chDate: string;
    returnDate: string | null;
    jobberId: string | null;
    lengthInch: number | null;
    astar: string;
  },
): Promise<void> {
  const { error } = await sb
    .from('raw_challan')
    .update({
      challan_no: d.challanNo.trim() || null,
      design_no: d.designNo.trim() || null,
      ch_date: d.chDate,
      return_date: d.returnDate || null,
      jobber_id: d.jobberId,
      length_inch: d.lengthInch,
      astar: d.astar.trim() || null,
    })
    .eq('id', id);
  if (error) throw error;
}

/** Replace a challan's cloth lines (admin edit). New rows go in first and the old
 *  ones are removed afterwards, so a failure never leaves the challan empty. For
 *  a Factory challan the linked lot (groups + lines) is rebuilt to match — refused
 *  once production on that lot has started. */
export async function updateChallanLines(challanId: string, lines: ChallanLineDraft[]): Promise<void> {
  if (!lines.length) throw new Error('A challan needs at least one cloth line.');
  const ws = await workshopId();
  const { data: ch, error: cErr } = await sb
    .from('raw_challan')
    .select('job_type, lot_id, recv_date, lines:raw_challan_line(id)')
    .eq('id', challanId)
    .is('deleted_at', null)
    .single();
  if (cErr) throw cErr;
  const lotId = (ch.lot_id as string | null) ?? null;
  const isFactory = ch.job_type === 'factory';
  if (isFactory && lotId && (await lotInProduction(lotId))) {
    throw new Error("Lot already in production — cloth can't be changed.");
  }
  if (!isFactory && ch.recv_date) {
    throw new Error("Goods already received — cloth can't be changed.");
  }
  const oldIds = ((ch.lines as { id: string }[] | null) ?? []).map((l) => l.id);

  const rows = lines.map((l) => ({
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
  const { error: iErr } = await sb.from('raw_challan_line').insert(rows);
  if (iErr) throw iErr;
  for (const oid of oldIds) {
    const { error } = await sb.from('raw_challan_line').delete().eq('id', oid);
    if (error) throw error;
  }

  const topCut = lines.find((l) => l.cat !== 'bottom')?.metresPerPiece ?? null;
  const bottomCut = lines.find((l) => l.cat === 'bottom')?.metresPerPiece ?? null;
  const { error: uErr } = await sb.from('raw_challan').update({ top_cut: topCut, bottom_cut: bottomCut }).eq('id', challanId);
  if (uErr) throw uErr;

  if (isFactory && lotId) {
    const { error: e1 } = await sb.from('lot_lines').delete().eq('lot_id', lotId);
    if (e1) throw e1;
    const { error: e2 } = await sb.from('lot_groups').delete().eq('lot_id', lotId);
    if (e2) throw e2;
    const colours: string[] = [];
    for (const l of lines) if (l.colour && !colours.includes(l.colour)) colours.push(l.colour);
    const { error: e3 } = await sb.from('lots').update({ colours }).eq('id', lotId);
    if (e3) throw e3;
    await insertLotGroups(lotId, lines);
  }
}

// ------------------------------- receive goods ------------------------------
export interface ReceiveLine {
  lineId: string;
  recvSizes: number[]; // [M, L, XL, XXL]
}
/** Record received goods for an outside challan: per-line recv_sizes, the
 *  challan's recv date/note, and a factory_lot_no (max+1) if it has none yet.
 *  The challan is closed ONLY when the full sent quantity is back; a partial
 *  receipt leaves it Open so more can be received later. */
export async function receiveChallan(
  challanId: string,
  lines: ReceiveLine[],
  recvDate: string,
  recvNote: string,
  hasFactoryLotNo: boolean,
): Promise<void> {
  // Sent totals (to decide completeness).
  const { data: sentRows } = await sb
    .from('raw_challan_line')
    .select('sizes')
    .eq('challan_id', challanId)
    .is('deleted_at', null);
  let sent = 0;
  for (const r of sentRows ?? []) {
    for (const v of (r.sizes as number[] | null) ?? []) sent += Number(v) || 0;
  }
  let got = 0;
  for (const l of lines) {
    for (const v of l.recvSizes) got += Number(v) || 0;
    const { error } = await sb
      .from('raw_challan_line')
      .update({ recv_sizes: l.recvSizes })
      .eq('id', l.lineId);
    if (error) throw error;
  }
  const complete = sent > 0 && got >= sent;
  const upd: Record<string, any> = { recv_date: recvDate, recv_note: recvNote.trim(), closed: complete };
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
  challanNext: number;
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
      challan_next: Number.isFinite(s.challanNext) && s.challanNext > 0 ? Math.floor(s.challanNext) : 1,
    },
    { onConflict: 'workshop_id' },
  );
  if (error) throw error;
}

export { nowIso };
