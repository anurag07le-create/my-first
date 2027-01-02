import { sb } from '@/lib/supabase/client';
import { currentUid } from '@/lib/db/auth';
import { getWorkshop, workshopId } from '@/lib/db/workshop';
import { uploadFile, BUCKETS } from '@/lib/db/storage';
import {
  asRates,
  parseLot,
  parseLotLine,
  parseLotGroup,
  type Lot,
  type LotDraft,
  type LotGroup,
  type LotLine,
} from '@/lib/types';

const nowIso = () => new Date().toISOString();

/** Ported from app/lib/data/lots_repo.dart. */

export async function lotById(id: string): Promise<Lot> {
  const { data, error } = await sb.from('lots').select('*').eq('id', id).single();
  if (error) throw error;
  return parseLot(data);
}

/** Every line a worker is assigned to (jobber / trimmer / packer). */
export async function linesForWorker(workerId: string): Promise<LotLine[]> {
  const { data, error } = await sb
    .from('lot_lines')
    .select('*')
    .or(`jobber_id.eq.${workerId},trimmer_id.eq.${workerId},packer_id.eq.${workerId}`);
  if (error) throw error;
  return (data ?? []).map(parseLotLine);
}

export async function lotGroups(lotId: string): Promise<LotGroup[]> {
  const { data, error } = await sb.from('lot_groups').select('*').eq('lot_id', lotId).order('idx');
  if (error) throw error;
  return (data ?? []).map(parseLotGroup);
}

export async function logEvent(lotId: string | null, event: string, fin = false): Promise<void> {
  // Best-effort audit trail: a failed log write must never fail (or mask) the
  // main mutation that already succeeded, so errors are swallowed on purpose.
  try {
    await sb.from('activity_log').insert({
      workshop_id: await workshopId(),
      lot_id: lotId,
      actor_id: await currentUid(),
      event,
      is_fin: fin,
    });
  } catch {
    /* intentionally ignored */
  }
}

/** Create a lot with its groups and lines. Throws 23505 on dup challan/design. */
export async function createLot(d: LotDraft): Promise<Lot> {
  const ws = await workshopId();
  const { data: lotRow, error } = await sb
    .from('lots')
    .insert({
      workshop_id: ws,
      challan_no: d.challanNo,
      design_no: d.designNo,
      master_id: d.masterId,
      colours: d.colours,
      photo_url: d.photoUrl,
      pattern_top: d.patternTop,
      pattern_pant: d.patternPant,
    })
    .select()
    .single();
  if (error) throw error;
  const lot = parseLot(lotRow);

  let lineIdx = 0;
  for (let gi = 0; gi < d.groups.length; gi++) {
    const g = d.groups[gi];
    const { data: gRow, error: gErr } = await sb
      .from('lot_groups')
      .insert({ lot_id: lot.id, idx: gi, colour: g.colour, type: g.type })
      .select('id')
      .single();
    if (gErr) throw gErr;
    const groupId = gRow.id as string;
    const lines: Record<string, any>[] = [];
    for (const [size, qty] of Object.entries(g.sizes)) {
      if (qty > 0) {
        lines.push({ lot_id: lot.id, group_id: groupId, idx: lineIdx++, size, qty, stage: 0 });
      }
    }
    if (lines.length) {
      const { error: lErr } = await sb.from('lot_lines').insert(lines);
      if (lErr) throw lErr;
    }
  }
  await applyPatternRates(lot);
  await logEvent(lot.id, `Lot ${lot.lotNo} created`);
  return lot;
}

async function applyPatternRates(lot: Lot): Promise<void> {
  const rates: Record<string, number> = {};
  const add = async (pid: string | null, garment: string) => {
    if (!pid) return;
    const { data, error } = await sb.from('patterns').select('rates').eq('id', pid).maybeSingle();
    if (error) throw error;
    const r = (data?.rates as Record<string, number>) ?? {};
    for (const dept of ['cut', 'stitch', 'trim', 'iron']) {
      const v = r[`${dept}_${garment}`];
      if (v != null && v > 0) rates[`${dept}_${garment}`] = v;
    }
  };
  await add(lot.patternTop, 'top');
  await add(lot.patternPant, 'pant');
  if (Object.keys(rates).length) {
    const { error } = await sb.from('lots').update({ rates }).eq('id', lot.id);
    if (error) throw error;
  }
}

export async function setRates(lotId: string, rates: Record<string, number>): Promise<void> {
  const { error } = await sb.from('lots').update({ rates }).eq('id', lotId);
  if (error) throw error;
  await logEvent(lotId, 'Rates updated', true);
}

// ---- stage transitions (pass the current line so ts merges correctly) ----
/**
 * Distinct lots where this worker is the ACTIVE assignee: jobber at stitching
 * (stage 1), trimmer at trimming (3), or packer at packing (4).
 */
export async function workerActiveLots(workerId: string): Promise<Set<string>> {
  const { data, error } = await sb
    .from('lot_lines')
    .select('lot_id, stage, jobber_id, trimmer_id, packer_id')
    .or(`jobber_id.eq.${workerId},trimmer_id.eq.${workerId},packer_id.eq.${workerId}`);
  if (error) throw error;
  const lots = new Set<string>();
  for (const r of data ?? []) {
    const stage = Number(r.stage);
    const active =
      (r.jobber_id === workerId && stage === 1) ||
      (r.trimmer_id === workerId && stage === 3) ||
      (r.packer_id === workerId && stage === 4);
    if (active) lots.add(r.lot_id as string);
  }
  return lots;
}

/** A worker may hold at most `workshops.max_active_lots` (default 2) active lots at once. */
async function capActiveLots(workerId: string, lotId: string): Promise<void> {
  // Read fresh each time so a changed limit applies without a reload.
  const max = (await getWorkshop())?.maxActiveLots ?? 2;
  const active = await workerActiveLots(workerId);
  if (active.size >= max && !active.has(lotId)) {
    throw new Error(`This worker already has ${max} active lots. Finish one before assigning another.`);
  }
}

export async function assignStitch(x: LotLine, workerId: string, label: string): Promise<void> {
  await capActiveLots(workerId, x.lotId);
  const ts = { ...x.ts, j: nowIso() };
  const { data, error } = await sb
    .from('lot_lines')
    .update({ jobber_id: workerId, stage: 1, ts })
    .eq('id', x.id)
    .eq('stage', x.stage)
    .select('id');
  if (error) throw error;
  if (!data || data.length === 0) throw new Error('This job already changed — refresh.');
  await logEvent(x.lotId, `Stitching assigned: ${label}`);
}

/**
 * Split a pending size across several jobbers (patch-037). The server swaps the
 * line for one stitching line per jobber; shares must add up to x.qty.
 */
export async function splitLine(x: LotLine, shares: { jobberId: string; pieces: number }[]): Promise<void> {
  for (const s of shares) await capActiveLots(s.jobberId, x.lotId);
  const { error } = await sb.rpc('split_lot_line', {
    p_line_id: x.id,
    p_shares: shares.map((s) => ({ jobber_id: s.jobberId, pieces: s.pieces })),
  });
  if (error) throw error;
  await logEvent(x.lotId, `Split ${x.size} across ${shares.length} jobbers`);
}

export async function changeJobber(x: LotLine, label: string): Promise<void> {
  const ts = { ...x.ts };
  delete ts.j;
  const { error } = await sb
    .from('lot_lines')
    .update({ jobber_id: null, stage: 0, recv_stitch: null, reason_stitch: null, ts })
    .eq('id', x.id);
  if (error) throw error;
  await logEvent(x.lotId, `Jobber removed: ${label}`);
}

/**
 * SUBMITS received pieces for admin approval (no stage change). When a WORKER
 * submits from the worker UI, pass their payable `workerId` (from
 * ensureMyWorker) so they are stamped as the actor for this stage and Pay
 * credits them. When the ADMIN records from the lot screen, omit workerId so the
 * already-assigned worker is kept.
 */
export async function recordReceived(
  x: LotLine,
  qty: number,
  reason: string | null,
  label: string,
  photoPath = '',
  workerId?: string | null,
): Promise<void> {
  const upd: Record<string, any> = {
    pending_qty: qty,
    pending_reason: reason,
    pending_photo: photoPath === '' ? null : photoPath,
    pending_by: await currentUid(),
    pending_at: nowIso(),
  };
  if (workerId) {
    const field = ({ 1: 'jobber_id', 2: 'qc_by', 3: 'trimmer_id', 4: 'packer_id' } as Record<number, string>)[x.stage];
    if (field) upd[field] = workerId;
  }
  const { data, error } = await sb
    .from('lot_lines')
    .update(upd)
    .eq('id', x.id)
    .eq('stage', x.stage)
    .select('id');
  if (error) throw error;
  if (!data || data.length === 0) throw new Error('This job already moved on — refresh.');
  await logEvent(x.lotId, `Submitted for approval: ${label}, ${qty}`);
}

/**
 * Find-or-create the logged-in worker's payable `workers` row (linked by
 * user_id) via the ensure_my_worker RPC, returning its id. Used by the worker UI
 * to attribute submitted work for Pay.
 */
export async function ensureMyWorker(): Promise<string | null> {
  const { data, error } = await sb.rpc('ensure_my_worker');
  if (error) throw error;
  const s = `${data ?? ''}`;
  return s === '' ? null : s;
}

/** The caller's own rate overrides (lot rates are the fallback). */
export async function myWorkerRates(): Promise<Record<string, number>> {
  const { data, error } = await sb.rpc('my_worker_rates');
  if (error) throw error;
  return asRates(data);
}

/** Amount the caller has already been paid, summed per lot id. */
export async function myPaidByLot(): Promise<Record<string, number>> {
  const { data, error } = await sb.rpc('my_payments');
  if (error) throw error;
  const m: Record<string, number> = {};
  for (const r of (data as { lot_id: string; amount: number }[]) ?? []) {
    if (r.lot_id) m[r.lot_id] = (m[r.lot_id] ?? 0) + Number(r.amount ?? 0);
  }
  return m;
}

/** Admin approves a pending submission: applies the pieces and advances. */
export async function approvePending(x: LotLine, label: string): Promise<void> {
  if (x.pendingQty == null) return;
  const qty = x.pendingQty;
  const reason = x.pendingReason;
  const ts = { ...x.ts };
  const upd: Record<string, any> = {};
  let ev: string;
  if (x.stage === 1) {
    Object.assign(upd, { recv_stitch: qty, reason_stitch: reason, stage: 2 });
    ts['2'] = nowIso();
    ev = 'Stitching approved';
  } else if (x.stage === 2) {
    // QC submission → advance to trimming (no piece change at QC).
    Object.assign(upd, { stage: 3 });
    ts['3'] = nowIso();
    ev = 'QC approved';
  } else if (x.stage === 3) {
    Object.assign(upd, { recv_trim: qty, reason_trim: reason, stage: 4 });
    ts['4'] = nowIso();
    ev = 'Trimming approved';
  } else {
    Object.assign(upd, { recv_iron: qty, reason_iron: reason, stage: 5 });
    ts['5'] = nowIso();
    ev = 'Packing approved';
  }
  upd.ts = ts;
  if (x.pendingPhoto != null) upd.photos = { ...x.photos, [`${x.stage}`]: x.pendingPhoto };
  Object.assign(upd, {
    pending_qty: null,
    pending_reason: null,
    pending_photo: null,
    pending_by: null,
    pending_at: null,
  });
  const { error } = await sb.from('lot_lines').update(upd).eq('id', x.id);
  if (error) throw error;
  const short = reason != null && reason !== '' ? ` (${reason})` : '';
  await logEvent(x.lotId, `${ev}: ${label}, ${qty}${short}`);
}

/** Admin rejects a pending submission: clears it, line stays for resubmit. */
export async function rejectPending(x: LotLine, label: string): Promise<void> {
  const { error } = await sb
    .from('lot_lines')
    .update({
      pending_qty: null,
      pending_reason: null,
      pending_photo: null,
      pending_by: null,
      pending_at: null,
    })
    .eq('id', x.id);
  if (error) throw error;
  await logEvent(x.lotId, `Submission rejected: ${label}`);
}

/**
 * Admin only: undo the last receipt — send a line back one stage, clearing the
 * pieces/reason recorded on the way in and any pending submission. Used when a
 * stage was received/completed by mistake. Applies to every stage.
 */
export async function undoStage(x: LotLine, label: string): Promise<void> {
  const cur = x.stage;
  if (cur <= 1) throw new Error('Nothing to undo — this job is still at the first stage.');
  const ts = { ...x.ts };
  const upd: Record<string, any> = { stage: cur - 1 };
  let ev: string;
  if (cur === 2) {
    Object.assign(upd, { recv_stitch: null, reason_stitch: null });
    ev = 'Stitching undone';
  } else if (cur === 3) {
    ev = 'QC undone';
  } else if (cur === 4) {
    Object.assign(upd, { recv_trim: null, reason_trim: null });
    ev = 'Trimming undone';
  } else {
    Object.assign(upd, { recv_iron: null, reason_iron: null });
    ev = 'Packing undone';
  }
  delete ts[`${cur}`];
  upd.ts = ts;
  Object.assign(upd, {
    pending_qty: null,
    pending_reason: null,
    pending_photo: null,
    pending_by: null,
    pending_at: null,
  });
  const { data, error } = await sb
    .from('lot_lines')
    .update(upd)
    .eq('id', x.id)
    .eq('stage', cur)
    .select('id');
  if (error) throw error;
  if (!data || data.length === 0) throw new Error('This job already moved on — refresh.');
  await logEvent(x.lotId, `${ev}: ${label}`);
}

/**
 * QC passes a line (stage 2 → 3) directly. When a QC team member does it from
 * the team UI, pass their payable workerId to stamp qc_by (Pay attribution).
 */
export async function qcApprove(x: LotLine, label: string, workerId?: string | null): Promise<void> {
  const ts = { ...x.ts, '3': nowIso() };
  const upd: Record<string, any> = { stage: 3, ts };
  if (workerId) upd.qc_by = workerId;
  const { data, error } = await sb.from('lot_lines').update(upd).eq('id', x.id).eq('stage', 2).select('id');
  if (error) throw error;
  if (!data || data.length === 0) throw new Error('This job already moved on — refresh.');
  await logEvent(x.lotId, `QC approved: ${label}`);
}

/**
 * A manager records the assigned worker's completed pieces and advances the
 * stage directly (workers only view; the manager receives on their behalf).
 * The already-assigned worker keeps the credit, so Pay stays correct. There is
 * no pending/approval step — the manager recording IS the check.
 */
export async function managerReceive(
  x: LotLine,
  qty: number,
  reason: string | null,
  label: string,
): Promise<void> {
  const ts = { ...x.ts };
  const upd: Record<string, any> = {};
  let ev: string;
  if (x.stage === 1) {
    Object.assign(upd, { recv_stitch: qty, reason_stitch: reason, stage: 2 });
    ts['2'] = nowIso();
    ev = 'Stitching received';
  } else if (x.stage === 3) {
    Object.assign(upd, { recv_trim: qty, reason_trim: reason, stage: 4 });
    ts['4'] = nowIso();
    ev = 'Trimming received';
  } else {
    Object.assign(upd, { recv_iron: qty, reason_iron: reason, stage: 5 });
    ts['5'] = nowIso();
    ev = 'Packing received';
  }
  upd.ts = ts;
  const { data, error } = await sb
    .from('lot_lines')
    .update(upd)
    .eq('id', x.id)
    .eq('stage', x.stage)
    .select('id');
  if (error) throw error;
  if (!data || data.length === 0) throw new Error('This job already moved on — refresh.');
  const short = reason != null && reason !== '' ? ` (${reason})` : '';
  await logEvent(x.lotId, `${ev}: ${label}, ${qty}${short}`);
}

/** field: 'trimmer_id' or 'packer_id' */
export async function assignWorker(
  x: LotLine,
  field: 'trimmer_id' | 'packer_id',
  workerId: string,
  label: string,
): Promise<void> {
  await capActiveLots(workerId, x.lotId);
  const key = field === 'trimmer_id' ? 'tj' : 'ij';
  const ts = { ...x.ts, [key]: nowIso() };
  const { error } = await sb.from('lot_lines').update({ [field]: workerId, ts }).eq('id', x.id);
  if (error) throw error;
  const noun = field === 'trimmer_id' ? 'Trimmer' : 'Packer';
  await logEvent(x.lotId, `${noun} assigned: ${label}`);
}

export async function changeWorker(
  x: LotLine,
  field: 'trimmer_id' | 'packer_id',
  label: string,
): Promise<void> {
  const key = field === 'trimmer_id' ? 'tj' : 'ij';
  const ts = { ...x.ts };
  delete ts[key];
  const { error } = await sb.from('lot_lines').update({ [field]: null, ts }).eq('id', x.id);
  if (error) throw error;
  const noun = field === 'trimmer_id' ? 'Trimmer' : 'Packer';
  await logEvent(x.lotId, `${noun} removed: ${label}`);
}

export async function saveInvoice(lotId: string, inv: string): Promise<void> {
  const { error } = await sb
    .from('lots')
    .update({ invoice_no: inv, invoiced_at: nowIso() })
    .eq('id', lotId);
  if (error) throw error;
  await logEvent(lotId, `Invoice saved: ${inv}`);
}

export async function closeLot(lotId: string): Promise<void> {
  const { error } = await sb.from('lots').update({ closed_at: nowIso() }).eq('id', lotId);
  if (error) throw error;
  await logEvent(lotId, 'Lot closed');
}

// ------------------------------ sample approval -----------------------------
export async function setSamplePhoto(lotId: string, photo: Blob): Promise<void> {
  const path = await uploadFile(BUCKETS.lot, photo, `sample/${lotId}-${Date.now()}.jpg`);
  const { error } = await sb.rpc('set_sample_photo', { p_lot_id: lotId, p_url: path });
  if (error) throw error;
  await logEvent(lotId, 'Sample photo uploaded');
}
export async function approveSample(lotId: string): Promise<void> {
  const { error } = await sb.rpc('approve_sample', { p_lot_id: lotId });
  if (error) throw error;
  await logEvent(lotId, 'Sample approved');
}
export async function rejectSample(lotId: string, note?: string): Promise<void> {
  const { error } = await sb.rpc('reject_sample', { p_lot_id: lotId, p_note: note ?? null });
  if (error) throw error;
  await logEvent(lotId, note ? `Sample sent back: ${note}` : 'Sample sent back');
}

export async function deleteLot(lotId: string): Promise<void> {
  const { error } = await sb.from('lots').delete().eq('id', lotId);
  if (error) throw error;
  await logEvent(lotId, 'Lot deleted');
}
