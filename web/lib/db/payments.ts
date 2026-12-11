import { sb } from '@/lib/supabase/client';
import { workshopId } from '@/lib/db/workshop';
import { fetchAll } from '@/lib/db/fetchAll';
import {
  asRates,
  garmentFromDb,
  garmentLabel,
  parseLot,
  parseLotLine,
  parsePayment,
  payItemDue,
  type GarmentType,
  type Lot,
  type LotLine,
  type PayItem,
  type PayMode,
  type Payment,
} from '@/lib/types';

const GARMENTS: GarmentType[] = ['top', 'pant'];

/**
 * Computes every amount owed across all lots (admin-only; reads payments).
 * Ported verbatim from app/lib/data/payments_repo.dart so numbers match.
 */
export async function computeDues(): Promise<PayItem[]> {
  // Any failed read must abort: a missing payments/rates read would look like
  // "nothing owed / nothing paid" and risk a double payment.
  const [lotRows, lineRows, groupRows, workerRows, payRows, wpRows] = await Promise.all([
    fetchAll('lots', '*', { column: 'id' }),
    fetchAll('lot_lines', '*', { column: 'id' }),
    fetchAll('lot_groups', '*', { column: 'id' }),
    fetchAll('workers', 'id,full_name', { column: 'id' }),
    fetchAll('payments', 'id,lot_id,pay_key,amount', { column: 'id' }),
    fetchAll('worker_private', 'worker_id, rates', { column: 'worker_id' }),
  ]);

  const lots: Lot[] = lotRows.map(parseLot);
  const lines: LotLine[] = lineRows.map(parseLotLine);

  const workerRates: Record<string, Record<string, number>> = {};
  for (const w of wpRows) workerRates[w.worker_id as string] = asRates(w.rates);

  const groupType: Record<string, GarmentType> = {};
  for (const g of groupRows) groupType[g.id as string] = garmentFromDb(g.type as string);

  const wname: Record<string, string> = {};
  for (const w of workerRows) wname[w.id as string] = (w.full_name as string) ?? '';

  const paid: Record<string, number> = {};
  for (const p of payRows) {
    const k = `${p.lot_id}|${p.pay_key}`;
    paid[k] = (paid[k] ?? 0) + Number(p.amount ?? 0);
  }

  const linesByLot: Record<string, LotLine[]> = {};
  for (const l of lines) (linesByLot[l.lotId] ??= []).push(l);

  const items: PayItem[] = [];
  for (const lot of lots) {
    const ll = linesByLot[lot.id] ?? [];
    const gt = (x: LotLine): GarmentType => groupType[x.groupId] ?? 'top';
    // worker override rate falls back to the lot rate when not set
    const wrate = (wid: string | null, dept: string, t: GarmentType): number => {
      const key = `${dept}_${t}`;
      const wr = wid == null ? null : workerRates[wid];
      return (wr == null ? null : wr[key]) ?? lot.rates[key] ?? 0;
    };

    const add = (
      key: string,
      kind: string,
      cat: string,
      wid: string,
      pcs: number,
      amt: number,
      calc: string | null,
    ) => {
      const a = Math.round(amt * 100) / 100;
      if (a <= 0) return;
      items.push({
        lotId: lot.id,
        lotNo: lot.lotNo,
        workerId: wid,
        payeeName: wname[wid] ?? '',
        payKey: key,
        kind,
        category: cat,
        pieces: pcs,
        amount: a,
        paid: paid[`${lot.id}|${key}`] ?? 0,
        calc,
      });
    };

    // cutting
    if (lot.masterId && lot.masterId !== '') {
      let pieces = 0;
      let amt = 0;
      const parts: string[] = [];
      for (const t of GARMENTS) {
        const p = ll.filter((x) => gt(x) === t).reduce((a, x) => a + x.qty, 0);
        const r = wrate(lot.masterId, 'cut', t);
        pieces += p;
        amt += p * r;
        if (p > 0 && r > 0) parts.push(`${p} ${garmentLabel[t].toLowerCase()} × ₹${r}`);
      }
      add('cut', 'Cutting', 'cut', lot.masterId, pieces, amt, parts.join(' + '));
    }

    // stitching by jobber & garment
    const jobbers = new Set(ll.filter((x) => x.jobberId).map((x) => x.jobberId!));
    for (const t of GARMENTS) {
      for (const jid of jobbers) {
        const rows = ll.filter((x) => x.jobberId === jid && x.stage >= 2 && gt(x) === t);
        const pcs = rows.reduce((a, x) => a + x.q2, 0);
        const r = wrate(jid, 'stitch', t);
        add(
          `stitch_${t}:${jid}`,
          `Stitching, ${garmentLabel[t].toLowerCase()}`,
          t,
          jid,
          pcs,
          pcs * r,
          pcs > 0 && r > 0 ? `${pcs} × ₹${r}` : null,
        );
      }
    }

    // trimming by trimmer
    const trimmers = new Set(ll.filter((x) => x.trimmerId).map((x) => x.trimmerId!));
    for (const tid of trimmers) {
      let pcs = 0;
      let amt = 0;
      for (const x of ll.filter((x) => x.trimmerId === tid && x.stage >= 4)) {
        pcs += x.q3;
        amt += x.q3 * wrate(tid, 'trim', gt(x));
      }
      add(`trim:${tid}`, 'Thread trimming', 'trim', tid, pcs, amt, null);
    }

    // ironing by packer
    const packers = new Set(ll.filter((x) => x.packerId).map((x) => x.packerId!));
    for (const pid of packers) {
      let pcs = 0;
      let amt = 0;
      for (const x of ll.filter((x) => x.packerId === pid && x.stage >= 5)) {
        pcs += x.q4;
        amt += x.q4 * wrate(pid, 'iron', gt(x));
      }
      add(`iron:${pid}`, 'Ironing & packing', 'press', pid, pcs, amt, null);
    }
  }
  return items;
}

/** Records a payment for each item's outstanding due. */
export async function markPaid(
  items: PayItem[],
  opts: { mode?: PayMode; slipUrl?: string | null; note?: string | null } = {},
): Promise<void> {
  const ws = await workshopId();
  const rows: Record<string, any>[] = [];
  for (const it of items) {
    const due = payItemDue(it);
    if (due <= 0) continue;
    rows.push({
      workshop_id: ws,
      lot_id: it.lotId,
      worker_id: it.workerId,
      pay_key: it.payKey,
      kind: it.kind,
      amount: due,
      mode: opts.mode ?? 'cash',
      slip_url: opts.slipUrl ?? null,
      note: opts.note ?? null,
    });
  }
  if (rows.length) {
    const { error } = await sb.from('payments').insert(rows);
    if (error) throw error;
  }
}

export async function paymentHistory(): Promise<Payment[]> {
  const { data, error } = await sb.from('payments').select('*').order('paid_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map(parsePayment);
}
