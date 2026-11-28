import { sb } from '@/lib/supabase/client';
import { computeDues } from '@/lib/db/payments';
import { fetchAll } from '@/lib/db/fetchAll';
import { dateOnly, dateShort, lotLabel, numStr } from '@/lib/format';
import { stageLabel } from '@/lib/stages';
import {
  asDate,
  garmentFromDb,
  garmentLabel,
  parseLot,
  parseLotGroup,
  parseLotLine,
  parsePattern,
  parsePayment,
  parseWorker,
  payItemDue,
  payModeLabel,
  workTypeLabel,
  type Lot,
  type LotGroup,
  type LotLine,
  type PayItem,
  type Worker,
} from '@/lib/types';

/** Ported from app/lib/data/reports_repo.dart. CSV-ready tables for the admin. */

export interface ReportInfo {
  key: string;
  title: string;
  desc: string;
}

export const REPORTS: ReportInfo[] = [
  { key: 'lots', title: 'All lots', desc: 'All lots with design, colours, pieces, invoice and status.' },
  { key: 'jobs', title: 'Jobs', desc: 'Every line of every lot with department, person and status.' },
  { key: 'jobs_person', title: 'Jobs by person', desc: 'Work done by each person, lot by lot, with pieces and status.' },
  { key: 'shortages', title: 'Shortages & reasons', desc: 'Pieces given vs received at each stage, with reasons.' },
  { key: 'rates', title: 'Rates per lot', desc: 'Cutting, stitching, trimming and ironing rates for tops and pants on each lot.' },
  { key: 'patterns', title: 'Rate patterns', desc: 'Saved rate patterns with every per-piece rate.' },
  { key: 'payments', title: 'Payments (paid & due)', desc: 'Amount earned, paid and due per person and lot.' },
  { key: 'summary', title: 'Summary by person', desc: 'Per person: lots, pieces, total earned, paid and due.' },
  { key: 'pay_history', title: 'Payment history', desc: 'Every payment made, with date, mode and note. Uses the date range.' },
  { key: 'performance', title: 'Worker performance', desc: 'Per worker: lots, pieces by stage, shortages, defect rate, earnings' },
  { key: 'people', title: 'People directory', desc: 'Workers with mobile numbers and work types.' },
  { key: 'activity', title: 'Activity log', desc: 'Lot event log (non-financial events). Uses the date range.' },
];

export const REPORT_GROUPS: { title: string; keys: string[] }[] = [
  { title: 'Production', keys: ['lots', 'jobs', 'jobs_person', 'shortages', 'performance', 'activity'] },
  { title: 'Money', keys: ['rates', 'patterns', 'payments', 'summary', 'pay_history'] },
  { title: 'People', keys: ['people'] },
];

/** Reports whose rows honour the from/to date range. */
export const TIME_BASED = new Set(['pay_history', 'activity']);

async function all(table: string, cols = '*'): Promise<Record<string, any>[]> {
  // Paged + throws on error so a failed/truncated read never yields a short report.
  return fetchAll(table, cols);
}

/** Inclusive date-range check on local calendar days. */
function inRange(t: Date | null, from?: Date | null, to?: Date | null): boolean {
  if (!from && !to) return true;
  if (!t) return false;
  const l = new Date(t);
  if (from && l < new Date(from.getFullYear(), from.getMonth(), from.getDate())) return false;
  if (to && l >= new Date(to.getFullYear(), to.getMonth(), to.getDate() + 1)) return false;
  return true;
}

const RATE_COLS: [string, string][] = [
  ['cut_top', 'Cut top'],
  ['cut_pant', 'Cut pant'],
  ['stitch_top', 'Stitch top'],
  ['stitch_pant', 'Stitch pant'],
  ['trim_top', 'Trim top'],
  ['trim_pant', 'Trim pant'],
  ['iron_top', 'Iron top'],
  ['iron_pant', 'Iron pant'],
];

async function workersMap(): Promise<Record<string, Worker>> {
  const m: Record<string, Worker> = {};
  for (const row of await all('workers')) m[row.id as string] = parseWorker(row);
  return m;
}
async function lotList(): Promise<Lot[]> {
  return (await all('lots')).map(parseLot);
}

export async function reportRows(key: string, from?: Date | null, to?: Date | null): Promise<string[][]> {
  switch (key) {
    case 'lots':
      return lots();
    case 'jobs':
      return jobs();
    case 'jobs_person':
      return jobsByPerson();
    case 'rates':
      return rates();
    case 'patterns':
      return patterns();
    case 'payments':
      return payments();
    case 'summary':
      return summary();
    case 'pay_history':
      return payHistory(from, to);
    case 'shortages':
      return shortages();
    case 'performance':
      return performance();
    case 'people':
      return people();
    case 'activity':
      return activity(from, to);
  }
  throw new Error(`Unknown report: ${key}`);
}

async function lots(): Promise<string[][]> {
  const list = await lotList();
  const lines = (await all('lot_lines')).map(parseLotLine);
  const pieces: Record<string, number> = {};
  for (const l of lines) pieces[l.lotId] = (pieces[l.lotId] ?? 0) + l.qty;
  list.sort((a, b) => a.lotNo - b.lotNo);
  return [
    ['Lot', 'Created', 'Challan', 'Design', 'Colours', 'Pieces', 'Invoice', 'Status'],
    ...list.map((l) => [
      lotLabel(l.lotNo),
      dateOnly(l.createdAt),
      l.challanNo,
      l.designNo,
      l.colours.join(' / '),
      `${pieces[l.id] ?? 0}`,
      l.invoiceNo ?? '',
      l.closedAt ? 'Closed' : l.invoiceNo ? 'Invoiced' : 'Open',
    ]),
  ];
}

async function jobs(): Promise<string[][]> {
  const lotsById: Record<string, Lot> = {};
  for (const l of await lotList()) lotsById[l.id] = l;
  const groups: Record<string, LotGroup> = {};
  for (const g of await all('lot_groups')) groups[g.id as string] = parseLotGroup(g);
  const lines = (await all('lot_lines')).map(parseLotLine);
  const workers = await workersMap();
  const wn = (id?: string | null) => (id ? workers[id]?.fullName ?? '' : '');
  lines.sort((a, b) => {
    const la = lotsById[a.lotId]?.lotNo ?? 0;
    const lb = lotsById[b.lotId]?.lotNo ?? 0;
    return la !== lb ? la - lb : a.idx - b.idx;
  });
  const dept = (s: number) => (s === 0 || s === 1 ? 'Stitching' : s === 2 ? 'QC' : s === 3 ? 'Trimming' : 'Packing');
  return [
    ['Lot', 'Design', 'Colour', 'Type', 'Size', 'Department', 'Person', 'Pieces', 'Status'],
    ...lines.map((l) => [
      lotLabel(lotsById[l.lotId]?.lotNo ?? 0),
      lotsById[l.lotId]?.designNo ?? '',
      groups[l.groupId]?.colour ?? '',
      groups[l.groupId] ? garmentLabel[groups[l.groupId].type] : '',
      l.size,
      dept(l.stage),
      wn(l.stage >= 4 ? l.packerId : l.stage === 3 ? l.trimmerId : l.jobberId),
      `${l.effectiveQty}`,
      stageLabel(l.stage),
    ]),
  ];
}

async function jobsByPerson(): Promise<string[][]> {
  const lotsById: Record<string, Lot> = {};
  for (const l of await lotList()) lotsById[l.id] = l;
  const groups: Record<string, LotGroup> = {};
  for (const g of await all('lot_groups')) groups[g.id as string] = parseLotGroup(g);
  const lines = (await all('lot_lines')).map(parseLotLine);
  const workers = await workersMap();
  const out: string[][] = [];
  const add = (wid: string | null, work: string, l: LotLine, pcs: number) => {
    if (!wid) return;
    out.push([
      workers[wid]?.fullName ?? '',
      work,
      lotLabel(lotsById[l.lotId]?.lotNo ?? 0),
      lotsById[l.lotId]?.designNo ?? '',
      groups[l.groupId]?.colour ?? '',
      groups[l.groupId] ? garmentLabel[groups[l.groupId].type] : '',
      l.size,
      `${pcs}`,
      stageLabel(l.stage),
    ]);
  };
  for (const l of lines) {
    add(l.jobberId, 'Stitching', l, l.qty);
    add(l.qcBy, 'QC', l, l.q2);
    add(l.trimmerId, 'Thread trimming', l, l.q2);
    add(l.packerId, 'Ironing & packing', l, l.q3);
  }
  out.sort((a, b) => {
    const c = a[0].localeCompare(b[0]);
    if (c !== 0) return c;
    return a[2] !== b[2] ? a[2].localeCompare(b[2]) : a[1].localeCompare(b[1]);
  });
  return [['Person', 'Work', 'Lot', 'Design', 'Colour', 'Type', 'Size', 'Pieces', 'Status'], ...out];
}

async function rates(): Promise<string[][]> {
  const list = await lotList();
  list.sort((a, b) => a.lotNo - b.lotNo);
  return [
    ['Lot', 'Design', ...RATE_COLS.map((c) => c[1])],
    ...list.map((l) => [lotLabel(l.lotNo), l.designNo, ...RATE_COLS.map((c) => numStr(l.rates[c[0]] ?? 0))]),
  ];
}

async function patterns(): Promise<string[][]> {
  const ps = (await all('patterns')).map(parsePattern);
  ps.sort((a, b) => a.name.localeCompare(b.name));
  return [
    ['Pattern', ...RATE_COLS.map((c) => c[1])],
    ...ps.map((p) => [p.name, ...RATE_COLS.map((c) => numStr(p.rates[c[0]] ?? 0))]),
  ];
}

async function payments(): Promise<string[][]> {
  const items = await computeDues();
  items.sort((a, b) => (a.payeeName.localeCompare(b.payeeName) !== 0 ? a.payeeName.localeCompare(b.payeeName) : a.lotNo - b.lotNo));
  return [
    ['Person', 'Work', 'Lot', 'Pieces', 'Amount', 'Paid', 'Due'],
    ...items.map((i) => [
      i.payeeName,
      i.kind,
      lotLabel(i.lotNo),
      `${i.pieces}`,
      numStr(i.amount),
      numStr(i.paid),
      numStr(payItemDue(i)),
    ]),
  ];
}

async function summary(): Promise<string[][]> {
  const items = await computeDues();
  const by: Record<string, PayItem[]> = {};
  for (const i of items) (by[i.payeeName] ??= []).push(i);
  const names = Object.keys(by).sort();
  return [
    ['Person', 'Lots', 'Pieces', 'Total', 'Paid', 'Due'],
    ...names.map((n) => {
      const arr = by[n];
      const due = arr.reduce((a, i) => a + payItemDue(i), 0);
      return [
        n,
        `${new Set(arr.map((i) => i.lotId)).size}`,
        `${arr.reduce((a, i) => a + i.pieces, 0)}`,
        numStr(arr.reduce((a, i) => a + i.amount, 0)),
        numStr(arr.reduce((a, i) => a + i.paid, 0)),
        numStr(due),
      ];
    }),
  ];
}

async function payHistory(from?: Date | null, to?: Date | null): Promise<string[][]> {
  const lotsById: Record<string, Lot> = {};
  for (const l of await lotList()) lotsById[l.id] = l;
  const workers = await workersMap();
  const pays = (await all('payments')).map(parsePayment).filter((p) => inRange(p.paidAt, from, to));
  pays.sort((a, b) => (b.paidAt?.getTime() ?? 0) - (a.paidAt?.getTime() ?? 0));
  return [
    ['Date', 'Person', 'Lot', 'Work', 'Amount', 'Mode', 'Note'],
    ...pays.map((p) => [
      dateShort(p.paidAt),
      p.workerId ? workers[p.workerId]?.fullName ?? '' : '',
      p.lotId ? lotLabel(lotsById[p.lotId]?.lotNo ?? 0) : '',
      p.kind,
      numStr(p.amount),
      payModeLabel[p.mode],
      p.note ?? '',
    ]),
  ];
}

async function shortages(): Promise<string[][]> {
  const lotsById: Record<string, Lot> = {};
  for (const l of await lotList()) lotsById[l.id] = l;
  const lines = (await all('lot_lines')).map(parseLotLine);
  const workers = await workersMap();
  const wn = (id?: string | null) => (id ? workers[id]?.fullName ?? '' : '');
  const out: string[][] = [['Lot', 'Stage', 'Size', 'Given', 'Received', 'Short', 'Reason', 'Person']];
  const add = (l: LotLine, stage: string, given: number, recv: number | null, reason: string | null, person: string | null) => {
    if (recv == null || recv >= given) return;
    out.push([lotLabel(lotsById[l.lotId]?.lotNo ?? 0), stage, l.size, `${given}`, `${recv}`, `${given - recv}`, reason ?? '', wn(person)]);
  };
  for (const l of lines) {
    add(l, 'Stitching', l.qty, l.recvStitch, l.reasonStitch, l.jobberId);
    add(l, 'Thread trimming', l.q2, l.recvTrim, l.reasonTrim, l.trimmerId);
    add(l, 'Ironing & packing', l.q3, l.recvIron, l.reasonIron, l.packerId);
  }
  return out;
}

async function performance(): Promise<string[][]> {
  const workers = await workersMap();
  const lines = (await all('lot_lines')).map(parseLotLine);
  const dues = await computeDues();

  const lotsBy: Record<string, Set<string>> = {};
  const stitched: Record<string, number> = {};
  const qcd: Record<string, number> = {};
  const trimmed: Record<string, number> = {};
  const packed: Record<string, number> = {};
  const shortage: Record<string, number> = {};
  const handled: Record<string, number> = {};
  const earned: Record<string, number> = {};
  const touch = (wid: string, l: LotLine) => (lotsBy[wid] ??= new Set()).add(l.lotId);
  const inc = (m: Record<string, number>, wid: string, v: number) => (m[wid] = (m[wid] ?? 0) + v);

  for (const l of lines) {
    if (l.jobberId) {
      touch(l.jobberId, l);
      inc(handled, l.jobberId, l.qty);
      inc(shortage, l.jobberId, l.shortStitch);
      if (l.stage >= 2) inc(stitched, l.jobberId, l.q2);
    }
    if (l.qcBy) {
      touch(l.qcBy, l);
      if (l.stage >= 3) inc(qcd, l.qcBy, l.q2);
    }
    if (l.trimmerId) {
      touch(l.trimmerId, l);
      inc(handled, l.trimmerId, l.q2);
      if (l.recvTrim != null && l.recvTrim < l.q2) inc(shortage, l.trimmerId, l.q2 - l.recvTrim);
      if (l.stage >= 4) inc(trimmed, l.trimmerId, l.q3);
    }
    if (l.packerId) {
      touch(l.packerId, l);
      inc(handled, l.packerId, l.q3);
      if (l.recvIron != null && l.recvIron < l.q3) inc(shortage, l.packerId, l.q3 - l.recvIron);
      if (l.stage >= 5) inc(packed, l.packerId, l.q4);
    }
  }
  for (const d of dues) {
    earned[d.workerId] = (earned[d.workerId] ?? 0) + d.amount;
    (lotsBy[d.workerId] ??= new Set()).add(d.lotId);
  }
  const ids = [...new Set([...Object.keys(lotsBy), ...Object.keys(earned)])]
    .filter((id) => workers[id])
    .sort((a, b) => workers[a].fullName.localeCompare(workers[b].fullName));
  return [
    ['Person', 'Role(s)', 'Lots worked', 'Pieces stitched', "Pieces QC'd", 'Pieces trimmed', 'Pieces packed', 'Shortage pieces', 'Defect rate %', 'Amount earned'],
    ...ids.map((id) => [
      workers[id].fullName,
      workers[id].types.map((t) => workTypeLabel[t]).join(', '),
      `${lotsBy[id]?.size ?? 0}`,
      `${stitched[id] ?? 0}`,
      `${qcd[id] ?? 0}`,
      `${trimmed[id] ?? 0}`,
      `${packed[id] ?? 0}`,
      `${shortage[id] ?? 0}`,
      (handled[id] ?? 0) > 0 ? (((shortage[id] ?? 0) * 100) / handled[id]).toFixed(1) : '0.0',
      numStr(earned[id] ?? 0),
    ]),
  ];
}

async function people(): Promise<string[][]> {
  const ws = Object.values(await workersMap()).sort((a, b) => a.fullName.localeCompare(b.fullName));
  return [['Name', 'Mobile', 'Types'], ...ws.map((w) => [w.fullName, w.mobile, w.types.map((t) => workTypeLabel[t]).join(', ')])];
}

async function activity(from?: Date | null, to?: Date | null): Promise<string[][]> {
  const lotsById: Record<string, Lot> = {};
  for (const l of await lotList()) lotsById[l.id] = l;
  const data: Record<string, any>[] = [];
  for (let off = 0; ; off += 1000) {
    const { data: page, error } = await sb
      .from('activity_log')
      .select('*')
      .eq('is_fin', false)
      .order('created_at', { ascending: false })
      .order('id')
      .range(off, off + 999);
    if (error) throw error;
    data.push(...(page ?? []));
    if ((page ?? []).length < 1000) break;
  }
  const rows = data.filter((e: any) => inRange(asDate(e.created_at), from, to));
  return [
    ['Date', 'Lot', 'Event'],
    ...rows.map((e: any) => [
      dateShort(asDate(e.created_at)),
      e.lot_id ? lotLabel(lotsById[e.lot_id]?.lotNo ?? 0) : '',
      `${e.event ?? ''}`,
    ]),
  ];
}

/** CSV text with UTF-8 BOM (so Excel reads Indian names correctly). */
export function toCsv(rows: string[][]): string {
  const q = (s: string) =>
    /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  return '﻿' + rows.map((r) => r.map(q).join(',')).join('\r\n');
}

/** Trigger a browser download of CSV text. */
export function downloadCsv(filename: string, csv: string): void {
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
}
